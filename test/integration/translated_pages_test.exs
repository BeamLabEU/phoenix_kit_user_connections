defmodule PhoenixKitUserConnections.Integration.TranslatedPagesTest do
  @moduledoc """
  The user page in Estonian, Russian, Ukrainian, German and French. Core's
  `nav_tabs` and `time_ago` read settings (the database), hence the sandbox and
  the `:integration` tag.
  """
  use ExUnit.Case, async: false

  import PhoenixKitUserConnections.Test.PageRender

  alias Ecto.Adapters.SQL.Sandbox
  alias PhoenixKitUserConnections.Test.Repo

  @moduletag :integration

  setup do
    pid = Sandbox.start_owner!(Repo, shared: true)
    previous = Gettext.get_locale()

    on_exit(fn ->
      Gettext.put_locale(previous)
      Sandbox.stop_owner(pid)
    end)

    :ok
  end

  @at ~U[2026-01-01 00:00:00Z]

  test "tab strip, heading and empty state in Estonian" do
    html = render_user("et", user_assigns("connections"))

    assert html =~ "Jälgijad"
    assert html =~ "Taotlused"
    assert html =~ "Sinu seosed"
    assert html =~ "Seoseid veel pole"
    refute html =~ "No connections yet"
    refute html =~ "Your Connections"
  end

  test "empty states of every tab in Russian" do
    assert render_user("ru", user_assigns("followers")) =~ "Подписчиков пока нет"
    assert render_user("ru", user_assigns("following")) =~ "Вы пока ни на кого не подписаны"
    assert render_user("ru", user_assigns("requests")) =~ "Нет ожидающих запросов"
    assert render_user("ru", user_assigns("blocked")) =~ "Нет заблокированных пользователей"
  end

  test "following and requests in Russian" do
    other = user(2)

    following =
      render_user(
        "ru",
        user_assigns("following", %{items: [%{inserted_at: @at, followed: other}]})
      )

    assert following =~ "Отписаться"
    assert following =~ "Люди, на которых вы подписаны"
    assert following =~ "Вы подписались"
    refute following =~ "Unfollow"

    requests =
      render_user(
        "ru",
        user_assigns("requests", %{
          incoming_requests: [%{uuid: "r1", requester: other, requested_at: @at}],
          outgoing_requests: [%{uuid: "r2", recipient: other, requested_at: @at}]
        })
      )

    assert requests =~ "Принять"
    assert requests =~ "Отклонить"
    assert requests =~ "Отменить"
    assert requests =~ "Входящие запросы"
    refute requests =~ ">Accept<"
  end

  test "blocked tab in Ukrainian, with the reason interpolated" do
    html =
      render_user(
        "uk",
        user_assigns("blocked", %{
          items: [%{inserted_at: @at, blocked: user(2), reason: "spam"}]
        })
      )

    assert html =~ "Розблокувати"
    assert html =~ "Причина: spam"
    refute html =~ "Unblock"
  end

  test "blocked tab in French keeps the space before the colon" do
    html =
      render_user(
        "fr",
        user_assigns("blocked", %{
          items: [%{inserted_at: @at, blocked: user(2), reason: "spam"}]
        })
      )

    assert html =~ "Motif : spam"
  end

  test "followers in German" do
    html =
      render_user(
        "de",
        user_assigns("followers", %{items: [%{inserted_at: @at, follower: user(2)}]})
      )

    assert html =~ "Folgt Ihnen:"
    assert html =~ "Ihre Follower"
  end
end
