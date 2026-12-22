defmodule Tymeslot.Infrastructure.DeploymentSettingsTest do
  use ExUnit.Case, async: true

  alias Tymeslot.Infrastructure.DeploymentSettings

  test "accepts explicitly saved default ports and renders the canonical origin" do
    assert {:ok, secure} = DeploymentSettings.parse_origin("https://example.test:443")
    assert URI.to_string(secure) == "https://example.test"
    assert {:ok, local} = DeploymentSettings.parse_origin("http://localhost:80")
    assert URI.to_string(local) == "http://localhost"
    assert :error = DeploymentSettings.parse_origin("https://example.test:443/path")
  end
end
