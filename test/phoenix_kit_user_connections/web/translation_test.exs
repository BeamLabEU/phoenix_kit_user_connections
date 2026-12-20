defmodule PhoenixKitUserConnections.Web.TranslationTest do
  @moduledoc """
  The pages render in the reader's locale, and nothing visible is left outside
  a gettext call, so a later string cannot slip in untranslated. The admin page
  renders without a database; the user page does not (core's `nav_tabs` and
  `time_ago` read settings), so its render tests are in
  `integration/translated_pages_test.exs`.
  """
  use ExUnit.Case, async: true

  import PhoenixKitUserConnections.Test.PageRender

  alias PhoenixKitUserConnections.Gettext, as: Backend
  alias PhoenixKitUserConnections.Test.TextScan

  setup do
    previous = Gettext.get_locale()
    on_exit(fn -> Gettext.put_locale(previous) end)
    :ok
  end

  describe "admin page" do
    test "renders its headings and settings text in the locale" do
      et = render_admin("et")
      assert et =~ "Statistika"
      assert et =~ "Mooduli seadistus"
      assert et =~ "Suhete tüübid"
      assert et =~ "Luba seoste moodul"
      refute et =~ "Module Configuration"

      ru = render_admin("ru")
      assert ru =~ "Статистика"
      assert ru =~ "Включить модуль связей"
      refute ru =~ "Enable Connections Module"

      uk = render_admin("uk")
      assert uk =~ "Налаштування модуля"
      refute uk =~ "Module Configuration"
    end

    test "renders English in en" do
      en = render_admin("en")
      assert en =~ "Statistics"
      assert en =~ "Enable Connections Module"
    end
  end

  describe "flash and redirect texts" do
    test "resolve in Estonian from this module's backend, not core's" do
      for {msgid, expected} <- [
            {"Unfollowed successfully", "Jälgimine lõpetatud"},
            {"Connection accepted!", "Seos on vastu võetud!"},
            {"Request cancelled", "Taotlus tühistati"},
            {"Connections module is not enabled", "Seoste moodul pole lubatud"},
            {"Please log in", "Palun logi sisse"},
            {"Access denied", "Juurdepääs keelatud"}
          ] do
        assert Gettext.with_locale(Backend, "et", fn ->
                 Gettext.dgettext(Backend, "default", msgid)
               end) == expected
      end
    end
  end

  describe "no untranslated text left in the sources" do
    # `{path, offender}` pairs that are deliberately plain. The offender
    # tuple is matched whole, kind included, so the allowance cannot silently
    # cover a different shape that reuses the same literal.
    @allow [
      # The permission label: no `gettext_backend`, so core's wider catalogue
      # translates it (see `permission_metadata/0`).
      {"lib/phoenix_kit_user_connections.ex", {:label, "Connections"}}
    ]

    test "no HEEx text, attribute or expression literal sits outside a gettext call" do
      offenders =
        for path <- Path.wildcard("lib/**/*.heex"),
            offender <- path |> File.read!() |> TextScan.heex_offenders(),
            do: {path, offender}

      assert offenders == []
    end

    test "no flash, page title or label/description literal in the Elixir sources" do
      offenders =
        for path <- Path.wildcard("lib/**/*.ex"),
            offender <- path |> File.read!() |> TextScan.ex_offenders(),
            {path, offender} not in @allow,
            do: {path, offender}

      assert offenders == []
    end
  end

  describe "the scanner, fail-first" do
    defp heex(source), do: TextScan.heex_offenders(source)
    defp ex(source), do: TextScan.ex_offenders(source)

    test "flags a bare text node" do
      assert [{:text, "Hello"}] = heex(~s|<div class="a">Hello <b>{@x}</b></div>|)
    end

    test "flags a quoted literal inside braces" do
      assert [{:expr, "Hello"}] = heex(~s|<p>{"Hello"}</p>|)
    end

    test "flags literals in an if/else inside braces" do
      assert [{:expr, "Save"}, {:expr, "Cancel"}] =
               heex(~s|<p>{if @x, do: "Save", else: "Cancel"}</p>|)
    end

    test "flags a literal in an inline <%= %>" do
      assert [{:erb, "Hello"}] = heex(~s|<p><%= "Hello" %></p>|)
    end

    test "flags prose attributes, quoted or in braces" do
      assert [{{:attr, "phx-disable-with"}, "Saving..."}] =
               heex(~s|<button phx-disable-with="Saving...">{@x}</button>|)

      assert [{{:attr, "data-confirm"}, "Are you sure?"}] =
               heex(~s|<button data-confirm="Are you sure?">{@x}</button>|)

      assert [{{:attr, "confirm"}, "Sure?"}] = heex(~s|<.btn confirm="Sure?" />|)
      assert [{{:attr, "title"}, "Hello"}] = heex(~s|<.x title={"Hello"} />|)
      assert [{{:attr, "aria-label"}, "Close"}] = heex(~s|<.x aria-label="Close" />|)
      assert [{{:attr, "placeholder"}, "Search"}] = heex(~s|<input placeholder="Search" />|)
      assert [{{:attr, "alt"}, "Logo of the site"}] = heex(~s|<img alt="Logo of the site" />|)
      assert [{{:attr, "description"}, "About it"}] = heex(~s|<.card description="About it" />|)
      assert [{{:attr, "subtitle"}, "More"}] = heex(~s|<.header subtitle={"More"} />|)
      assert [{{:attr, "tooltip"}, "Hint here"}] = heex(~s|<.badge tooltip="Hint here" />|)
    end

    test "flags a tab label literal" do
      assert [{:tab_label, "Foo"}] = heex(~s|<.nav_tabs tabs={[%{id: "a", label: "Foo"}]} />|)
    end

    test "flags a prose attribute in single quotes" do
      assert [{{:attr, "title"}, "Hello"}] = heex(~s|<.x title='Hello' />|)
    end

    test "a brace inside a quoted string is text, not structure" do
      # A lone closing brace used to end the {…} expression early, flagging
      # the rest of the string as a stray text node.
      assert heex(~s|<p>{gettext("a } b")}</p>|) == []

      # A lone opening brace used to swallow the rest of the file into the
      # expression, hiding the untranslated text after it from the scan.
      assert [{:text, "Hello"}] = heex(~s|<p>{gettext("a { b")}</p><div>Hello</div>|)

      # An escaped quote inside the string must not end it early either.
      assert heex(~s|<p>{gettext("a \\" } b")}</p>|) == []

      # Balanced braces in a string (the "%{reason}" shape) still scan clean.
      assert heex(~s|<p>{gettext("Reason: %{reason}", reason: @r)}</p>|) == []
    end

    test "accepts gettext calls, identifiers and logic literals" do
      assert heex(~s|<p>{gettext("Hello")}</p>|) == []
      assert heex(~s|<p>{pgettext("ctx", "Blocked")}</p>|) == []
      assert heex(~s|<p>{gettext("Reason: %{reason}", reason: @r)}</p>|) == []
      assert heex(~s|<p>{if @x, do: gettext("A"), else: gettext("B")}</p>|) == []
      assert heex(~s|<button phx-click="unfollow" title={gettext("Hi")}>{@n}</button>|) == []
      assert heex(~s|<%!-- Hello --%><p :if={@a > 1}>{@a}</p>|) == []
      assert heex(~s|<% if @tab == "followers" do %><p>{@x}</p><% end %>|) == []
      assert heex(~s|<%= if @tab == "followers" do %><p>{@x}</p><% end %>|) == []
      assert heex(~S'<span>{String.first(@email || "?")}</span>') == []
    end

    test "flags a literal flash, in every shape" do
      assert [{:flash, "Saved"}] = ex(~s|put_flash(socket, :info, "Saved")|)
      assert [{:flash, "Saved"}] = ex(~S'socket |> put_flash(:info, "Saved")')

      assert [{:flash, "A"}, {:flash, "B"}] =
               ex(~s|put_flash(socket, :info, if(ok, do: "A", else: "B"))|)

      assert [{{:variable, :flash}, "Disabled"}, {{:variable, :flash}, "Please log in"}] =
               ex("""
               message = if user, do: "Disabled", else: "Please log in"
               put_flash(socket, :error, message)
               """)
    end

    test "flags a literal page title and a label/description literal" do
      assert [{:page_title, "Connections"}] = ex(~s|assign(socket, :page_title, "Connections")|)
      assert [{:page_title, "Sub"}] = ex(~S'socket |> assign(:page_subtitle, "Sub")')
      assert [{:label, "Connections"}] = ex(~s|%{label: "Connections", icon: "x"}|)
      assert [{:description, "Hello there"}] = ex("%{description:\n \"Hello there\"}")
    end

    test "accepts translated flashes, titles and labels" do
      assert ex(~s|put_flash(socket, :info, gettext("Saved"))|) == []

      assert ex(~s|put_flash(:info, if(ok, do: gettext("A"), else: gettext("B")))|) == []

      assert ex("""
             message = if user, do: gettext("Disabled"), else: gettext("Please log in")
             put_flash(socket, :error, message)
             """) == []

      assert ex(~s|assign(:page_title, gettext("Connections"))|) == []
      assert ex(~s|%{label: gettext_noop("Connections"), icon: "hero-link"}|) == []
      assert ex(~s|%{description: gettext("Social things")}|) == []
    end
  end
end
