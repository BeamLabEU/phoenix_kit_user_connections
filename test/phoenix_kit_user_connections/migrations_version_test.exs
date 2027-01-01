defmodule PhoenixKitUserConnections.MigrationsVersionTest do
  @moduledoc """
  How the chain reads its installed version, through core's
  `PhoenixKit.Migrations.ModuleChain`: a missing table, each marker form, and a
  table without a marker. These are the answers the module's own reader gave
  before it moved to core, so an installed site reads the same version.
  """
  use ExUnit.Case, async: false

  alias Ecto.Adapters.SQL.Sandbox
  alias PhoenixKit.Migrations.ModuleChain
  alias PhoenixKitUserConnections.Migrations, as: Chain
  alias PhoenixKitUserConnections.Test.Repo, as: VersionRepo

  defmodule FailingRepo do
    def query(_sql, _params, _opts), do: {:error, %DBConnection.ConnectionError{message: "down"}}
  end

  defmodule ExitingRepo do
    def query(_sql, _params, _opts), do: exit(:noproc)
  end

  @moduletag :integration

  @prefix "pk_mc_version_test"
  @table "phoenix_kit_user_connections"

  setup do
    :ok = Sandbox.checkout(VersionRepo)
    VersionRepo.query!("CREATE SCHEMA #{@prefix}")
    :ok
  end

  defp create_version_table(comment) do
    VersionRepo.query!("CREATE TABLE #{@prefix}.#{@table} (id integer)")

    if comment do
      VersionRepo.query!("COMMENT ON TABLE #{@prefix}.#{@table} IS '#{comment}'")
    end
  end

  test "a schema without the version table reads 0" do
    assert Chain.migrated_version_runtime(prefix: @prefix) == 0
    assert Chain.migrated_version_runtime(%{prefix: @prefix}) == 0
  end

  for {comment, expected} <- [
        {nil, 0},
        {"pkucn_schema:1", 1},
        {"pkucn_schema:0", 0},
        {"pkucn_schema:-1", 0},
        {"pkucn_schema:1 ", 0},
        {"1", 0},
        {"not a version", 0}
      ] do
    test "a version table commented #{inspect(comment)} reads #{expected}" do
      create_version_table(unquote(comment))
      assert Chain.migrated_version_runtime(prefix: @prefix) == unquote(expected)
    end
  end

  test "the test database's own install reads the current version" do
    assert Chain.migrated_version_runtime() == Chain.current_version()
  end

  # The point of reading through core: 0 means "not installed", and core's update
  # task answers it with a migration that runs the chain from V1.
  test "a catalog that cannot be read raises instead of reading 0" do
    previous = Application.fetch_env!(:phoenix_kit, :repo)
    on_exit(fn -> Application.put_env(:phoenix_kit, :repo, previous) end)

    for repo <- [FailingRepo, ExitingRepo] do
      Application.put_env(:phoenix_kit, :repo, repo)

      assert_raise ModuleChain.UnreadableError, fn ->
        Chain.migrated_version_runtime(prefix: @prefix)
      end
    end
  end

  test "an invalid prefix raises instead of reading 0" do
    assert_raise ArgumentError, fn -> Chain.migrated_version_runtime(prefix: "bad prefix") end
  end
end
