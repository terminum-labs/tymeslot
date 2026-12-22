defmodule Tymeslot.Infrastructure.DeploymentSettings do
  @moduledoc false
  alias Tymeslot.AppSettings.AppSettingsQueries
  alias Tymeslot.Auth.{AdminBootstrap, Registration, UserQueries, UserSchema, UserTokenQueries}
  alias Tymeslot.Repo

  def initialize do
    {:ok, {session, data, origin, code}} = Repo.transaction(fn ->
      lock()
      claimed = AppSettingsQueries.admin_bootstrapped?() or Repo.exists?(UserSchema)
      Repo.query!("""
      INSERT INTO deployment_settings (id, session_key, data_key, public_origin, claimed_at)
      VALUES (1, $1, $2, $3, CASE WHEN $4 THEN now() END)
      ON CONFLICT (id) DO NOTHING
      """, [legacy_secret("LEGACY_SESSION_KEY", 64),
             deployment_data_key(), legacy_origin(), claimed])
      %{rows: [[session, data, origin, claimed_at]]} =
        Repo.query!("SELECT session_key, data_key, public_origin, claimed_at FROM deployment_settings WHERE id = 1")
      code = if claimed or claimed_at, do: nil, else: Base.url_encode64(:crypto.strong_rand_bytes(24), padding: false)
      if code do
        Repo.query!("UPDATE deployment_settings SET setup_code_hash = $1, expires_at = now() + interval '24 hours' WHERE id = 1", [digest(code)])
      end
      {session, data, origin, code}
    end)
    if code do
      IO.puts("Open /api/setup-owner to claim Tymeslot.\nTymeslot setup code: #{code}")
    end
    active_data_key = if keyring_configured?() or data == "", do: "-", else: data
    IO.puts("TERMINUM_SETTINGS #{session} #{active_data_key} #{origin || "-"} #{if code, do: "true", else: "false"}")
  end

  def claim(code, email, password, origin) do
    hash = digest(code)

    case Repo.query!("""
         SELECT 1 FROM deployment_settings
         WHERE id = 1 AND claimed_at IS NULL AND setup_code_hash = $1 AND expires_at > now()
         """, [hash]) do
      %{num_rows: 1} ->
        with {:ok, %{"email" => email, "password" => password}} <-
               Registration.validate_credentials(%{"email" => email, "password" => password}) do
          claim_verified(hash, email, password, origin)
        end
      _invalid -> {:error, :invalid}
    end
  end

  defp claim_verified(hash, email, password, origin) do
    Repo.transaction(fn ->
      lock()
      %{num_rows: count} = Repo.query!("""
      UPDATE deployment_settings SET setup_code_hash = NULL, expires_at = NULL,
        public_origin = $1, claimed_at = now()
      WHERE id = 1 AND claimed_at IS NULL AND setup_code_hash = $2 AND expires_at > now()
      """, [origin, hash])
      if count != 1 or Repo.exists?(UserSchema), do: Repo.rollback(:invalid)
      attrs = %{email: email, password: password, password_confirmation: password}
      with {:ok, user} <- UserQueries.create_user(attrs),
           {:ok, %{is_admin: true} = admin} <- AdminBootstrap.maybe_promote_first_user(user),
           {:ok, _verified} <- UserTokenQueries.consume_verification_token(admin) do
        :ok
      else
        _error -> Repo.rollback(:invalid)
      end
    end)
  end

  def parse_origin(value) when is_binary(value) do
    case URI.new(value) do
      {:ok, %URI{scheme: scheme, host: host, port: port, path: nil, userinfo: nil, query: nil, fragment: nil} = uri}
      when scheme in ["http", "https"] and is_binary(host) and host != "" and port in 1..65535 ->
        canonical = URI.to_string(uri)

        if value == canonical or
             (port == URI.default_port(scheme) and value == canonical <> ":#{port}"),
           do: {:ok, uri},
           else: :error
      _invalid -> :error
    end
  end
  def parse_origin(_value), do: :error

  def apply_origin(origin, uri) do
    module = TymeslotWeb.Endpoint
    config = Application.fetch_env!(:tymeslot, module)
    config = Keyword.merge(config,
      url: [scheme: uri.scheme, host: uri.host, port: uri.port], check_origin: [origin])
    Application.put_env(:tymeslot, module, config)
    module.config_change([{module, config}], [])
  end

  def update_origin(origin) do
    Repo.query!("UPDATE deployment_settings SET public_origin = $1 WHERE id = 1 AND claimed_at IS NOT NULL", [origin])
  end

  def origin do
    %{rows: [[origin]]} = Repo.query!("SELECT public_origin FROM deployment_settings WHERE id = 1")
    origin
  end

  defp lock, do: Repo.query!("SELECT pg_advisory_xact_lock(47050002)")
  defp digest(code), do: :crypto.hash(:sha256, code)
  defp secret(size), do: Base.encode64(:crypto.strong_rand_bytes(size))
  defp deployment_data_key do
    if keyring_configured?(), do: System.get_env("LEGACY_DATA_KEY", ""), else: legacy_secret("LEGACY_DATA_KEY", 48)
  end

  defp keyring_configured? do
    "DATA_ENCRYPTION_KEYS"
    |> System.get_env("")
    |> String.split(",")
    |> Enum.any?(&(String.trim(&1) != ""))
  end

  defp legacy_secret(key, size) do
    case System.get_env(key) do
      value when is_binary(value) and value != "" -> value
      _unset -> secret(size)
    end
  end
  defp legacy_origin, do: System.get_env("LEGACY_PUBLIC_ORIGIN")
end
