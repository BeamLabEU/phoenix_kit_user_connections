defmodule PhoenixKitUserConnections.GettextTest do
  @moduledoc """
  The module's own Gettext backend: the admin tab label, the stat labels and
  the permission description resolve through it (the permission label is plain,
  for core's catalogue), and the catalogues are complete and well-formed in
  every shipped locale.

  After adding or changing a string: `mix gettext.extract --merge
  --on-obsolete delete`, translate
  the new entries in every locale but `en`, and clear any `#, fuzzy` the merge
  left (Gettext ignores a fuzzy entry, so it would show English).
  """
  use ExUnit.Case, async: true

  alias PhoenixKit.Dashboard.Tab
  alias PhoenixKitUserConnections.Gettext, as: Backend

  @locales ~w(de en et fr ru uk)
  @translated_locales @locales -- ["en"]
  @pot "priv/gettext/default.pot"

  setup_all do
    Code.ensure_loaded!(PhoenixKitUserConnections)
    :ok
  end

  setup do
    previous = Gettext.get_locale()
    on_exit(fn -> Gettext.put_locale(previous) end)
    :ok
  end

  describe "backend" do
    test "is a Gettext backend answering dgettext lookups" do
      assert function_exported?(Backend, :__gettext__, 1)

      assert Gettext.with_locale(Backend, "et", fn ->
               Gettext.dgettext(Backend, "default", "Follows")
             end) == "Jälgimised"

      # `%{...}` interpolation goes through the same lookup.
      assert Gettext.with_locale(Backend, "fr", fn ->
               Gettext.dgettext(Backend, "default", "Reason: %{reason}", reason: "x")
             end) == "Motif : x"

      # A locale the backend has no catalogue for answers the msgid.
      assert Gettext.with_locale(Backend, "xx", fn ->
               Gettext.dgettext(Backend, "default", "Follows")
             end) == "Follows"
    end

    test "the package ships its catalogues" do
      assert "priv" in Mix.Project.config()[:package][:files]
    end

    test "every shipped locale has a catalogue" do
      for locale <- @locales do
        assert File.regular?("priv/gettext/#{locale}/LC_MESSAGES/default.po"), locale
      end

      shipped = "priv/gettext" |> File.ls!() |> Enum.filter(&File.dir?("priv/gettext/#{&1}"))
      assert Enum.sort(shipped) == @locales
    end
  end

  describe "tab and permission labels" do
    test "the admin tab label resolves through the backend, per locale" do
      [tab] = PhoenixKitUserConnections.admin_tabs()
      assert tab.gettext_backend == Backend

      for {locale, expected} <- [
            {"en", "Connections"},
            {"et", "Seosed"},
            {"ru", "Связи"},
            {"uk", "Зв'язки"},
            {"de", "Verbindungen"},
            {"fr", "Connexions"}
          ] do
        assert Gettext.with_locale(Backend, locale, fn -> Tab.localized_label(tab) end) ==
                 expected
      end
    end

    test "the permission label is plain, so core's wider catalogue translates it" do
      meta = PhoenixKitUserConnections.permission_metadata()
      assert meta.label == "Connections"
      refute Map.has_key?(meta, :gettext_backend)
    end

    test "the permission description follows the locale" do
      for {locale, expected} <- [
            {"en", "Social relationships with follows, mutual connections, and blocking"},
            {"et", "Sotsiaalsed suhted: jälgimised, vastastikused seosed ja blokeerimine"},
            {"ru", "Социальные отношения: подписки, взаимные связи и блокировки"}
          ] do
        Gettext.put_locale(Backend, locale)
        assert PhoenixKitUserConnections.permission_metadata().description == expected
      end
    end
  end

  describe "the locale core sets" do
    # Core's on_mount sets a backend locale for `PhoenixKitWeb.Gettext` only;
    # every other backend reads the process-global locale, which core sets to
    # the base language (`Gettext.put_locale/1`). The tests above set this
    # backend's own locale, a path production never takes, so this one runs
    # in a fresh process with nothing but the global locale.
    test "the backend follows the global locale with no backend locale set" do
      [tab] = PhoenixKitUserConnections.admin_tabs()

      result =
        fn ->
          Gettext.put_locale("ru")

          {Tab.localized_label(tab), PhoenixKitUserConnections.permission_metadata().description,
           Gettext.dgettext(Backend, "default", "Connections module is disabled")}
        end
        |> Task.async()
        |> Task.await()

      assert result ==
               {"Связи", "Социальные отношения: подписки, взаимные связи и блокировки",
                "Модуль связей отключён"}
    end
  end

  describe "catalogues" do
    test "the template is not empty" do
      assert length(messages(@pot)) > 40
    end

    test "every locale has every msgid of the template, and nothing else" do
      template = @pot |> messages() |> Enum.map(&key/1) |> Enum.sort()

      for locale <- @locales do
        keys = locale |> po_path() |> messages() |> Enum.map(&key/1) |> Enum.sort()
        assert keys == template, "#{locale}: entries differ from #{@pot}"
      end
    end

    test "no obsolete entries and no fuzzy entries" do
      for locale <- @locales do
        po = locale |> po_path() |> Expo.PO.parse_file!()
        refute File.read!(po_path(locale)) =~ ~r/^#~/m, "#{locale}: obsolete entries"

        for message <- po.messages do
          refute "fuzzy" in List.flatten(message.flags),
                 "#{locale}: fuzzy #{inspect(key(message))}"
        end
      end
    end

    test "every msgstr is filled in the translated locales" do
      for locale <- @translated_locales, message <- locale |> po_path() |> messages() do
        for str <- strings(message) do
          assert String.trim(str) != "", "#{locale}: empty msgstr for #{inspect(key(message))}"
        end
      end
    end

    test "english is consistent: all empty or all filled" do
      empties =
        for message <- "en" |> po_path() |> messages(), str <- strings(message) do
          String.trim(str) == ""
        end

      assert Enum.uniq(empties) |> length() == 1
    end

    test "every locale declares the right number of plural forms" do
      for {locale, nplurals} <- [
            {"en", 2},
            {"de", 2},
            {"et", 2},
            {"fr", 2},
            {"ru", 3},
            {"uk", 3}
          ] do
        po = locale |> po_path() |> Expo.PO.parse_file!()
        header = po.headers |> Enum.join()
        assert header =~ "nplurals=#{nplurals};", "#{locale}: #{header}"

        for %Expo.Message.Plural{} = message <- po.messages do
          assert map_size(message.msgstr) == nplurals,
                 "#{locale}: #{inspect(key(message))} has #{map_size(message.msgstr)} forms"
        end
      end

      fr = "fr" |> po_path() |> File.read!()
      assert fr =~ "plural=(n > 1)"
    end

    test "interpolations survive translation unchanged" do
      for locale <- @translated_locales, message <- locale |> po_path() |> messages() do
        source =
          message |> msgid_texts() |> Enum.flat_map(&bindings/1) |> Enum.uniq() |> Enum.sort()

        for str <- strings(message) do
          assert str |> bindings() |> Enum.uniq() |> Enum.sort() == source,
                 "#{locale}: #{inspect(key(message))} changes its %{...} names"
        end
      end
    end

    test "every msgid resolves to a translation in every translated locale" do
      for locale <- @translated_locales, message <- messages(@pot) do
        result =
          case message do
            %Expo.Message.Plural{} ->
              Backend.lngettext(
                locale,
                "default",
                ctx(message),
                IO.iodata_to_binary(message.msgid),
                IO.iodata_to_binary(message.msgid_plural),
                5,
                %{}
              )

            %Expo.Message.Singular{} ->
              Backend.lgettext(
                locale,
                "default",
                ctx(message),
                IO.iodata_to_binary(message.msgid),
                %{}
              )
          end

        refute match?({:default, _}, result), "#{locale}: #{inspect(key(message))}"
      end
    end
  end

  defp po_path(locale), do: "priv/gettext/#{locale}/LC_MESSAGES/default.po"

  defp messages(path), do: Expo.PO.parse_file!(path).messages

  defp ctx(%{msgctxt: nil}), do: nil
  defp ctx(%{msgctxt: ctxt}), do: IO.iodata_to_binary(ctxt)

  defp key(message), do: {ctx(message), IO.iodata_to_binary(message.msgid)}

  defp msgid_texts(%Expo.Message.Plural{} = m),
    do: [IO.iodata_to_binary(m.msgid), IO.iodata_to_binary(m.msgid_plural)]

  defp msgid_texts(m), do: [IO.iodata_to_binary(m.msgid)]

  defp strings(%Expo.Message.Plural{msgstr: msgstr}),
    do: msgstr |> Map.values() |> Enum.map(&IO.iodata_to_binary/1)

  defp strings(%Expo.Message.Singular{msgstr: msgstr}), do: [IO.iodata_to_binary(msgstr)]

  defp bindings(text), do: ~r/%\{(\w+)\}/ |> Regex.scan(text) |> Enum.map(&List.last/1)
end
