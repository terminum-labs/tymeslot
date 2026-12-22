defmodule TymeslotWeb.DeploymentController do
  use TymeslotWeb, :controller

  alias Tymeslot.Infrastructure.DeploymentSettings

  def show(conn, _params) do
    if System.get_env("TARGET_TERMINUM") == "true" do
      value = DeploymentSettings.origin() || TymeslotWeb.Endpoint.url()
      origin = value |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()
      csrf = Plug.CSRFProtection.get_csrf_token()

      html(conn, """
      <!doctype html><html lang="en"><meta charset="utf-8">
      <title>Deployment settings</title><h1>Deployment settings</h1>
      <form method="post">
        <input type="hidden" name="_csrf_token" value="#{csrf}">
        <label>Public origin <input name="origin" type="url" value="#{origin}" required></label>
        <button>Save public origin</button>
      </form></html>
      """)
    else
      send_resp(conn, 404, "Not found")
    end
  end

  def update(conn, %{"origin" => origin}) do
    with "true" <- System.get_env("TARGET_TERMINUM"),
         {:ok, uri} <- DeploymentSettings.parse_origin(origin) do
      DeploymentSettings.update_origin(URI.to_string(uri))
      text(conn, "Saved. Restart Tymeslot to apply the public origin.")
    else
      _ -> send_resp(conn, 400, "Invalid public origin")
    end
  end
end
