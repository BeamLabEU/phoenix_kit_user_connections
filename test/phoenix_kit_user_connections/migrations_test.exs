defmodule PhoenixKitUserConnections.MigrationsTest do
  use ExUnit.Case, async: true

  alias PhoenixKitUserConnections.Migrations

  @tables ~w(
    phoenix_kit_user_follows
    phoenix_kit_user_follows_history
    phoenix_kit_user_connections
    phoenix_kit_user_connections_history
    phoenix_kit_user_blocks
    phoenix_kit_user_blocks_history
  )

  # Every index the chain owns, constraint-backed ones excluded. The "guarded"
  # test below only scans statements that exist, so without this list all of
  # them could be deleted and it would still pass.
  @indexes ~w(
    phoenix_kit_user_follows_followed_uuid_idx
    phoenix_kit_user_follows_follower_uuid_idx
    phoenix_kit_user_follows_unique_idx
    phoenix_kit_user_follows_history_followed_uuid_idx
    phoenix_kit_user_follows_history_follower_uuid_idx
    phoenix_kit_user_follows_history_inserted_at_index
    phoenix_kit_user_connections_recipient_uuid_idx
    phoenix_kit_user_connections_requester_recipient_uidx
    phoenix_kit_user_connections_requester_uuid_idx
    phoenix_kit_user_connections_status_index
    phoenix_kit_user_connections_history_actor_uuid_idx
    phoenix_kit_user_connections_history_inserted_at_index
    phoenix_kit_user_connections_history_user_a_uuid_idx
    phoenix_kit_user_connections_history_user_b_uuid_idx
    phoenix_kit_user_blocks_blocked_uuid_idx
    phoenix_kit_user_blocks_blocker_uuid_idx
    phoenix_kit_user_blocks_unique_idx
    phoenix_kit_user_blocks_history_blocked_uuid_idx
    phoenix_kit_user_blocks_history_blocker_uuid_idx
    phoenix_kit_user_blocks_history_inserted_at_index
  )

  # 6 primary keys, 13 foreign keys.
  @constraints ~w(
    phoenix_kit_user_follows_pkey
    phoenix_kit_user_follows_history_pkey
    phoenix_kit_user_connections_pkey
    phoenix_kit_user_connections_history_pkey
    phoenix_kit_user_blocks_pkey
    phoenix_kit_user_blocks_history_pkey
    fk_user_follows_followed_uuid
    fk_user_follows_follower_uuid
    fk_user_follows_history_followed_uuid
    fk_user_follows_history_follower_uuid
    fk_user_connections_recipient_uuid
    fk_user_connections_requester_uuid
    fk_user_connections_history_actor_uuid
    fk_user_connections_history_user_a_uuid
    fk_user_connections_history_user_b_uuid
    fk_user_blocks_blocked_uuid
    fk_user_blocks_blocker_uuid
    fk_user_blocks_history_blocked_uuid
    fk_user_blocks_history_blocker_uuid
  )

  test "chain is V1 and marks phoenix_kit_user_connections" do
    assert Migrations.current_version() == 1
    assert Migrations.version_table() == "phoenix_kit_user_connections"
  end

  test "the module registers the chain" do
    assert PhoenixKitUserConnections.migration_module() == Migrations
  end

  test "up_statements creates every owned table idempotently and stamps the marker" do
    stmts = Migrations.up_statements("public")

    for t <- @tables do
      assert Enum.any?(stmts, &String.contains?(&1, "CREATE TABLE IF NOT EXISTS public.#{t} (")),
             "missing CREATE TABLE for #{t}"
    end

    assert Enum.count(stmts, &(&1 =~ ~r/CREATE TABLE/)) == length(@tables)

    assert List.last(stmts) ==
             "COMMENT ON TABLE public.phoenix_kit_user_connections IS 'pkucn_schema:1'"
  end

  test "up_statements/2 defaults target to current_version/0 and clamps above it" do
    assert Migrations.up_statements("public") == Migrations.up_statements("public", 1)
    assert Migrations.up_statements("public", 99) == Migrations.up_statements("public", 1)
  end

  test "no statement can destroy data, in either direction" do
    all = Migrations.up_statements("public") ++ Migrations.down_statements("public", 0)

    for s <- all do
      # FK referential actions are copied verbatim from core, not destructive
      # statements.
      scanned =
        Regex.replace(~r/ON DELETE (CASCADE|RESTRICT|SET NULL|SET DEFAULT|NO ACTION)/i, s, "")

      refute scanned =~ ~r/\b(DROP|TRUNCATE|DELETE)\b/i, "destructive statement: #{s}"
    end
  end

  test "every CREATE INDEX and constraint is guarded" do
    for s <- Migrations.up_statements("public"), s =~ ~r/CREATE (UNIQUE )?INDEX/ do
      assert s =~ ~r/CREATE (UNIQUE )?INDEX IF NOT EXISTS/
    end

    for s <- Migrations.up_statements("public"), s =~ ~r/ADD CONSTRAINT/ do
      assert s =~ ~r/DO \$(?:pk_guard)?\$/ and s =~ ~r/IF NOT EXISTS/
    end
  end

  test "every pinned index name appears inside a CREATE ... IF NOT EXISTS statement" do
    stmts = Migrations.up_statements("public")

    for name <- @indexes do
      assert Enum.any?(stmts, &(&1 =~ ~r/CREATE (UNIQUE )?INDEX IF NOT EXISTS #{name}\b/)),
             "missing guarded index #{name}"
    end

    assert length(@indexes) ==
             Enum.count(stmts, &(&1 =~ ~r/CREATE (UNIQUE )?INDEX IF NOT EXISTS/))
  end

  test "every pinned constraint name appears inside a guarded DO $$ block" do
    stmts = Migrations.up_statements("public")

    for name <- @constraints do
      assert Enum.any?(stmts, fn s ->
               s =~ ~r/DO \$(?:pk_guard)?\$/ and s =~ ~r/ADD CONSTRAINT #{name}\b/
             end),
             "missing guarded constraint #{name}"
    end

    assert length(@constraints) == Enum.count(stmts, &(&1 =~ ~r/DO \$(?:pk_guard)?\$/))
  end

  test "the guard checks the same table and schema the constraint is added to" do
    for s <- Migrations.up_statements("tenant_a"), s =~ ~r/DO \$(?:pk_guard)?\$/ do
      [_, name] = Regex.run(~r/c\.conname = '([^']+)'/, s)
      [_, table] = Regex.run(~r/t\.relname = '([^']+)'/, s)

      assert s =~ "n.nspname = 'tenant_a'"
      assert s =~ "ALTER TABLE tenant_a.#{table} ADD CONSTRAINT #{name} "
    end
  end

  test "each foreign key keeps core's delete action" do
    stmts = Migrations.up_statements("public")

    for {name, action} <- [
          {"fk_user_follows_followed_uuid", "CASCADE"},
          {"fk_user_follows_follower_uuid", "CASCADE"},
          {"fk_user_follows_history_followed_uuid", "CASCADE"},
          {"fk_user_follows_history_follower_uuid", "CASCADE"},
          {"fk_user_connections_recipient_uuid", "CASCADE"},
          {"fk_user_connections_requester_uuid", "CASCADE"},
          {"fk_user_connections_history_actor_uuid", "CASCADE"},
          {"fk_user_connections_history_user_a_uuid", "CASCADE"},
          {"fk_user_connections_history_user_b_uuid", "CASCADE"},
          {"fk_user_blocks_blocked_uuid", "CASCADE"},
          {"fk_user_blocks_blocker_uuid", "CASCADE"},
          {"fk_user_blocks_history_blocked_uuid", "CASCADE"},
          {"fk_user_blocks_history_blocker_uuid", "CASCADE"}
        ] do
      [fk] = Enum.filter(stmts, &(&1 =~ "ADD CONSTRAINT #{name} FOREIGN KEY"))
      assert fk =~ "ON DELETE #{action}", "#{name} should be ON DELETE #{action}"
    end
  end

  test "a prefix is threaded through tables, FK targets and the uuid default" do
    joined = Enum.join(Migrations.up_statements("tenant_a"), "\n")

    refute joined =~ "public."
    assert joined =~ "DEFAULT tenant_a.uuid_generate_v7()"
    assert joined =~ "REFERENCES tenant_a.phoenix_kit_users(uuid)"
    assert joined =~ "COMMENT ON TABLE tenant_a.phoenix_kit_user_connections IS 'pkucn_schema:1'"
  end

  test "down only rewrites the marker" do
    assert Migrations.down_statements("public", 0) ==
             ["COMMENT ON TABLE public.phoenix_kit_user_connections IS NULL"]

    assert Migrations.down_statements("public", 1) ==
             ["COMMENT ON TABLE public.phoenix_kit_user_connections IS 'pkucn_schema:1'"]
  end

  test "prefix is validated before it reaches DDL" do
    assert_raise ArgumentError, fn -> Migrations.up_statements("public; DROP") end
    assert_raise ArgumentError, fn -> Migrations.down_statements("x'y", 0) end
    assert_raise ArgumentError, fn -> Migrations.migrated_version_runtime(prefix: "a b") end
  end
end
