defmodule PhoenixKitUserConnections.Web.TranslationTest do
  @moduledoc """
  The two pages render in the reader's locale, and nothing visible is left
  outside a gettext call, so a later string cannot slip in untranslated.
  """
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias PhoenixKitUserConnections.Gettext, as: Backend
  alias PhoenixKitUserConnections.Web.Connections
  alias PhoenixKitUserConnections.Web.UserConnections

  setup do
    previous = Gettext.get_locale()
    on_exit(fn -> Gettext.put_locale(previous) end)
    :ok
  end

  defp user(n), do: %{uuid: "00000000-0000-0000-0000-00000000000#{n}", email: "u#{n}@example.com"}

  defp user_assigns(tab, extra \\ %{}) do
    me = user(1)

    Map.merge(
      %{
        __changed__: nil,
        flash: %{},
        page_title: "t",
        page_subtitle: "s",
        current_user: me,
        tab: tab,
        items: [],
        incoming_requests: [],
        outgoing_requests: [],
        followers_count: 1,
        following_count: 2,
        connections_count: 3,
        pending_count: 4,
        blocked_count: 5
      },
      extra
    )
  end

  defp render_user(locale, assigns) do
    Gettext.put_locale(Backend, locale)
    rendered_to_string(UserConnections.render(assigns))
  end

  defp render_admin(locale) do
    Gettext.put_locale(Backend, locale)

    rendered_to_string(
      Connections.render(%{
        __changed__: nil,
        flash: %{},
        enabled: true,
        stats: %{follows: 1, connections: 2, pending: 3, blocks: 4}
      })
    )
  end

  describe "admin page" do
    test "renders its headings and settings text in the locale" do
      et = render_admin("et")
      assert et =~ "Statistika"
      assert et =~ "Mooduli seadistus"
      assert et =~ "Suhete tüübid"
      refute et =~ "Module Configuration"

      ru = render_admin("ru")
      assert ru =~ "Статистика"
      assert ru =~ "Включить модуль связей"
      refute ru =~ "Enable Connections Module"
    end

    test "renders English in en" do
      en = render_admin("en")
      assert en =~ "Statistics"
      assert en =~ "Enable Connections Module"
    end
  end

  describe "user page" do
    test "tab strip, heading and empty state in Estonian" do
      html = render_user("et", user_assigns("connections"))

      assert html =~ "Jälgijad"
      assert html =~ "Taotlused"
      assert html =~ "Sinu ühendused"
      assert html =~ "Ühendusi veel pole"
      refute html =~ "No connections yet"
      refute html =~ "Your Connections"
    end

    test "buttons and labels in Russian" do
      other = user(2)

      following =
        render_user(
          "ru",
          user_assigns("following", %{
            items: [%{inserted_at: ~U[2026-01-01 00:00:00Z], followed: other}]
          })
        )

      assert following =~ "Отписаться"
      assert following =~ "Люди, на которых вы подписаны"
      refute following =~ "Unfollow"

      requests =
        render_user(
          "ru",
          user_assigns("requests", %{
            incoming_requests: [
              %{uuid: "r1", requester: other, requested_at: ~U[2026-01-01 00:00:00Z]}
            ],
            outgoing_requests: [
              %{uuid: "r2", recipient: other, requested_at: ~U[2026-01-01 00:00:00Z]}
            ]
          })
        )

      assert requests =~ "Принять"
      assert requests =~ "Отклонить"
      assert requests =~ "Входящие запросы"
      refute requests =~ ">Accept<"
    end

    test "blocked tab in Ukrainian" do
      html =
        render_user(
          "uk",
          user_assigns("blocked", %{
            items: [
              %{
                inserted_at: ~U[2026-01-01 00:00:00Z],
                blocked: user(2),
                reason: "spam"
              }
            ]
          })
        )

      assert html =~ "Розблокувати"
      assert html =~ "Причина: spam"
      refute html =~ "Unblock"
    end
  end

  describe "flash and title strings" do
    test "page titles and flash texts come from the backend" do
      for {locale, expected} <- [
            {"et", "Ühendused"},
            {"de", "Verbindungen"},
            {"fr", "Connexions"}
          ] do
        assert Gettext.with_locale(Backend, locale, fn ->
                 Gettext.dgettext(Backend, "default", "Connections")
               end) == expected
      end
    end
  end

  describe "no untranslated text left in the templates" do
    # Words that are the same in every language (names, not prose).
    @allow []

    @web_dir "lib/phoenix_kit_user_connections/web"

    test "no HEEx text node with letters sits outside a gettext call" do
      offenders =
        for path <- Path.wildcard("#{@web_dir}/**/*.heex"),
            text <- path |> File.read!() |> text_nodes(),
            text not in @allow,
            do: {path, text}

      assert offenders == []
    end

    test "no literal in a translatable HTML attribute or tab label" do
      offenders =
        for path <- Path.wildcard("#{@web_dir}/**/*.heex"),
            source = File.read!(path),
            [_, literal] <-
              Regex.scan(
                ~r/\b(?:title|aria-label|placeholder|alt|label|description|subtitle)(?:=|: ?)"([^"]*\p{L}[^"]*)"/u,
                source
              ),
            literal not in @allow,
            do: {path, literal}

      assert offenders == []
    end

    test "no literal string handed to a flash or a page title in the LiveViews" do
      offenders =
        for path <- Path.wildcard("#{@web_dir}/**/*.ex"),
            source = File.read!(path),
            [_, literal] <-
              Regex.scan(
                ~r/(?:put_flash\(\s*:\w+,\s*|assign\(\s*:page_(?:title|subtitle),\s*)"([^"]+)"/,
                source
              ),
            do: {path, literal}

      assert offenders == []
    end

    test "the scanner does flag a bare text node" do
      assert text_nodes(~s|<div class="a">Hello <b>{@x}</b></div>|) == ["Hello"]
      assert text_nodes(~s|<p>{gettext("Hello")}</p>|) == []
      assert text_nodes(~s|<%!-- Hello --%><p :if={@a > 1}>{@a}</p>|) == []
    end

    # The visible text runs of a HEEx source: what is left once comments, tags
    # (with their attributes), `{...}` expressions and `<% %>` blocks are cut.
    defp text_nodes(source) do
      source
      |> String.replace(~r/<%!--.*?--%>/s, "")
      |> scan("", [])
      |> Enum.map(&String.trim/1)
      |> Enum.filter(&(&1 =~ ~r/\p{L}/u))
    end

    defp scan("", buf, acc), do: [buf | acc]
    defp scan("<%" <> rest, buf, acc), do: scan(skip_to(rest, "%>"), "", [buf | acc])
    defp scan("<" <> rest, buf, acc), do: scan(skip_tag(rest), "", [buf | acc])
    defp scan("{" <> rest, buf, acc), do: scan(skip_braces(rest, 1), "", [buf | acc])
    defp scan(<<c::utf8, rest::binary>>, buf, acc), do: scan(rest, buf <> <<c::utf8>>, acc)

    defp skip_to(s, terminator) do
      case String.split(s, terminator, parts: 2) do
        [_, rest] -> rest
        [_] -> ""
      end
    end

    # Past the `>` that closes a tag, ignoring `>` inside quotes and braces.
    defp skip_tag(s), do: skip_tag(s, 0, nil)
    defp skip_tag("", _, _), do: ""

    defp skip_tag(<<q, rest::binary>>, d, nil) when q in [?", ?'] and d == 0,
      do: skip_tag(rest, d, q)

    defp skip_tag(<<q, rest::binary>>, d, q), do: skip_tag(rest, d, nil)
    defp skip_tag(<<?{, rest::binary>>, d, nil), do: skip_tag(rest, d + 1, nil)
    defp skip_tag(<<?}, rest::binary>>, d, nil), do: skip_tag(rest, max(d - 1, 0), nil)
    defp skip_tag(<<?>, rest::binary>>, 0, nil), do: rest
    defp skip_tag(<<_, rest::binary>>, d, q), do: skip_tag(rest, d, q)

    defp skip_braces("", _), do: ""
    defp skip_braces(<<?{, rest::binary>>, d), do: skip_braces(rest, d + 1)
    defp skip_braces(<<?}, rest::binary>>, 1), do: rest
    defp skip_braces(<<?}, rest::binary>>, d), do: skip_braces(rest, d - 1)
    defp skip_braces(<<_, rest::binary>>, d), do: skip_braces(rest, d)
  end
end
