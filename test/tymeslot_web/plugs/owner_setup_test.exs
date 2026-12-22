defmodule TymeslotWeb.Plugs.OwnerSetupTest do
  use ExUnit.Case, async: false

  import Plug.Test
  alias Tymeslot.Security.RateLimit
  alias TymeslotWeb.Plugs.OwnerSetup

  test "limits owner setup POSTs independently per client address" do
    previous = System.get_env("TYMESLOT_SETUP_PENDING")
    System.put_env("TYMESLOT_SETUP_PENDING", "true")
    on_exit(fn ->
      if previous do
        System.put_env("TYMESLOT_SETUP_PENDING", previous)
      else
        System.delete_env("TYMESLOT_SETUP_PENDING")
      end

      RateLimit.clear("owner_setup:192.0.2.40")
      RateLimit.clear("owner_setup:192.0.2.41")
    end)

    request = fn address ->
      request = conn(:post, "/api/setup-owner")
      OwnerSetup.call(%{request | remote_ip: address}, [])
    end

    for _attempt <- 1..5, do: assert(request.({192, 0, 2, 40}).status == 400)
    assert request.({192, 0, 2, 40}).status == 429
    assert request.({192, 0, 2, 41}).status == 400
  end
end
