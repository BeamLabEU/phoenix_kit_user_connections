defmodule PhoenixKitUserConnections.Integration.ModuleStatsGettextTest do
  @moduledoc """
  The labels of the card on core's Modules page are translated here, with this
  module's backend: core looks a label up in its own catalogue, which has no
  entry for them. The counts need the database, hence the sandbox.
  """
  use ExUnit.Case, async: false

  alias Ecto.Adapters.SQL.Sandbox
  alias PhoenixKitUserConnections.Gettext, as: Backend
  alias PhoenixKitUserConnections.Test.Repo

  @moduletag :integration

  setup do
    pid = Sandbox.start_owner!(Repo, shared: true)
    previous = Gettext.get_locale(Backend)

    on_exit(fn ->
      Gettext.put_locale(Backend, previous)
      Sandbox.stop_owner(pid)
    end)

    :ok
  end

  test "stat labels follow the locale" do
    for {locale, expected} <- [
          {"en", ["Follows", "Connections", "Blocks"]},
          {"et", ["Jälgimised", "Ühendused", "Blokeeringud"]},
          {"ru", ["Подписки", "Связи", "Блокировки"]},
          {"de", ["Folgebeziehungen", "Verbindungen", "Sperren"]}
        ] do
      Gettext.put_locale(Backend, locale)
      assert Enum.map(PhoenixKitUserConnections.module_stats(), & &1.label) == expected
    end
  end

  test "the values are still the counts" do
    assert Enum.all?(PhoenixKitUserConnections.module_stats(), &is_integer(&1.value))
  end
end
