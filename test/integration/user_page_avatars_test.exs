defmodule PhoenixKitUserConnections.Integration.UserPageAvatarsTest do
  @moduledoc """
  Every list on the user page draws people with core's `<.user_avatar>`: their
  picture when they have one, their initials when they do not. Core's
  components read settings (the database), hence the sandbox and the
  `:integration` tag.
  """
  use ExUnit.Case, async: false

  import PhoenixKitUserConnections.Test.PageRender

  alias Ecto.Adapters.SQL.Sandbox
  alias PhoenixKit.Users.Auth.User
  alias PhoenixKitUserConnections.Test.Repo

  @moduletag :integration

  @at ~U[2026-01-01 00:00:00Z]
  @picture "https://pictures.example.com/anna.png"

  setup do
    pid = Sandbox.start_owner!(Repo, shared: true)
    on_exit(fn -> Sandbox.stop_owner(pid) end)
  end

  defp person(attrs \\ %{}) do
    struct!(
      %User{
        uuid: "00000000-0000-0000-0000-000000000002",
        email: "anna@example.com",
        first_name: "Anna",
        last_name: "Kask"
      },
      attrs
    )
  end

  # Each list on the page, holding one row about `person`.
  defp lists(person) do
    [
      {"followers", %{items: [%{inserted_at: @at, follower: person}]}},
      {"following", %{items: [%{inserted_at: @at, followed: person}]}},
      {"connections",
       %{
         items: [
           %{
             requester_uuid: user(1).uuid,
             requester: user(1),
             recipient: person,
             responded_at: @at
           }
         ]
       }},
      {"requests", %{incoming_requests: [%{uuid: "r1", requester: person, requested_at: @at}]}},
      {"requests", %{outgoing_requests: [%{uuid: "r2", recipient: person, requested_at: @at}]}},
      {"blocked", %{items: [%{inserted_at: @at, blocked: person, reason: nil}]}}
    ]
  end

  test "a person's own picture is shown in every list" do
    person = person(%{custom_fields: %{"oauth_avatar_url" => @picture}})

    for {tab, rows} <- lists(person) do
      html = render_user("en", user_assigns(tab, rows))
      assert html =~ ~s(src="#{@picture}"), "no picture in #{tab} #{inspect(Map.keys(rows))}"
    end
  end

  test "a person without a picture is shown by their initials in every list" do
    for {tab, rows} <- lists(person()) do
      html = render_user("en", user_assigns(tab, rows))
      refute html =~ @picture
      assert html =~ ~r/data-fallback="true"[^>]*>\s*AK\s*</, "no initials in #{tab}"
    end
  end
end
