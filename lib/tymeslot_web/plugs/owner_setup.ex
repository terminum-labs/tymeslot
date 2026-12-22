defmodule TymeslotWeb.Plugs.OwnerSetup do
  @moduledoc false
  import Plug.Conn
  alias Tymeslot.Infrastructure.DeploymentSettings
  alias Tymeslot.Security.RateLimit
  alias TymeslotWeb.Helpers.ClientIP

  def init(opts), do: opts

  def call(conn, _opts) do
    case {System.get_env("TYMESLOT_SETUP_PENDING"), conn.request_path, conn.method} do
      {"true", "/api/setup-owner", "GET"} -> show(conn)
      {"true", "/api/setup-owner", "POST"} -> rate_limited_claim(conn)
      {_, "/api/setup-owner", _} -> respond(conn, 404, "Not found")
      {"true", path, _} when path != "/healthcheck" -> redirect(conn, "/api/setup-owner")
      _ -> conn
    end
  end

  defp show(conn) do
    conn
    |> put_resp_content_type("text/html")
    |> respond(200, """
    <!doctype html><html lang="en"><meta charset="utf-8">
    <title>Claim Tymeslot</title><h1>Claim Tymeslot</h1>
    <p>Get the setup code from the private deployment logs.</p>
    <form method="post">
      <p><label>Setup code <input name="code" autocomplete="off" required></label></p>
      <p><label>Email <input name="email" type="email" required></label></p>
      <p><label>Password <input name="password" type="password" autocomplete="new-password" required></label></p>
      <button>Claim owner account</button>
    </form></html>
    """)
  end

  defp rate_limited_claim(conn) do
    case RateLimit.hit("owner_setup:#{ClientIP.get(conn)}", :timer.minutes(1), 5) do
      {:allow, _count} ->
        claim(conn)

      {:deny, wait_ms} ->
        conn
        |> put_resp_header("retry-after", Integer.to_string(max(1, div(wait_ms + 999, 1000))))
        |> respond(429, "Too many owner setup attempts")
    end
  end

  defp claim(conn) do
    with [origin] <- get_req_header(conn, "origin"),
         {:ok, uri} <- DeploymentSettings.parse_origin(origin),
         true <- uri.scheme == "https" or uri.host in ["localhost", "127.0.0.1"],
         canonical = URI.to_string(uri),
         ["application/x-www-form-urlencoded" <> _] <- get_req_header(conn, "content-type"),
         site when site in [[], ["same-origin"]] <- get_req_header(conn, "sec-fetch-site"),
         %{"code" => code, "email" => email, "password" => password} <- conn.body_params,
         true <- is_binary(code) and Regex.match?(~r/\A[A-Za-z0-9_-]{32}\z/, code),
         true <- is_binary(email) and byte_size(email) <= 254,
         true <- is_binary(password) and byte_size(password) in 12..72,
         {:ok, :ok} <- DeploymentSettings.claim(code, email, password, canonical) do
      DeploymentSettings.apply_origin(canonical, uri)
      System.delete_env("TYMESLOT_SETUP_PENDING")
      redirect(conn, "/auth/login")
    else
      _ -> respond(conn, 400, "Invalid or expired setup code, origin, or account details")
    end
  end

  defp redirect(conn, path) do
    conn |> put_resp_header("location", path) |> respond(303, "")
  end

  defp respond(conn, status, body) do
    conn
    |> put_resp_header("cache-control", "no-store")
    |> put_resp_header("content-security-policy", "default-src 'none'; frame-ancestors 'none'; form-action 'self'")
    |> put_resp_header("referrer-policy", "same-origin")
    |> send_resp(status, body)
    |> halt()
  end
end
