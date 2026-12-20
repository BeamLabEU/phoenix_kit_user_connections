defmodule PhoenixKitUserConnections.Test.TextScan do
  @moduledoc """
  Finds user-visible English left outside a gettext call, in HEEx templates and
  in the Elixir that feeds them. Used by the translation tests; the shapes it
  recognises are pinned by fail-first cases there.

  HEEx: text nodes; `{...}` and inline `<%= ... %>` expressions (quoted
  literals outside a gettext call, so `{"Save"}` and
  `{if @x, do: "A", else: "B"}` are caught); and the attributes that carry
  prose (`title`, `aria-label`, `placeholder`, `alt`, `label`,
  `description`, `subtitle`, `tooltip`, `phx-disable-with`, `data-confirm`, `confirm`) whether written `="Text"` or
  `={...}`, plus `label: "Text"` entries in a tab list.

  Elixir: the text argument of `put_flash/3` (a literal, an `if`/`case` with
  literal branches, or a variable assigned from either), the value of
  `assign(:page_title | :page_subtitle, ...)`, and `label:` / `description:`
  keys given a literal.
  """

  @gettext ~r/\b(?:gettext|dgettext|pgettext|dpgettext|ngettext|dngettext|npgettext|dnpgettext)(?:_noop)?\(/
  @attrs ~w(title aria-label placeholder alt label description subtitle tooltip phx-disable-with data-confirm confirm)
  @letters ~r/\p{L}/u

  @doc "Offending text and literals of a HEEx source, as `{kind, text}` tuples."
  def heex_offenders(source) do
    source
    |> String.replace(~r/<%!--.*?--%>/s, "")
    |> tokens("", [])
    |> Enum.reverse()
    |> Enum.flat_map(&token_offenders/1)
  end

  @doc "Offending literals of an Elixir source, as `{kind, text}` tuples."
  def ex_offenders(source) do
    flashes(source) ++ titles(source) ++ keyed(source)
  end

  # ---- HEEx ------------------------------------------------------------

  defp tokens("", buf, acc), do: [{:text, buf} | acc]

  defp tokens("<%" <> rest, buf, acc) do
    {code, rest} = split_at(rest, "%>")
    tokens(rest, "", [{:erb, code}, {:text, buf} | acc])
  end

  defp tokens("<" <> rest, buf, acc) do
    {tag, rest} = read_tag(rest, "", 0, nil)
    tokens(rest, "", [{:tag, tag}, {:text, buf} | acc])
  end

  defp tokens("{" <> rest, buf, acc) do
    {code, rest} = read_braces(rest, "", 1, nil)
    tokens(rest, "", [{:expr, code}, {:text, buf} | acc])
  end

  defp tokens(<<c::utf8, rest::binary>>, buf, acc), do: tokens(rest, buf <> <<c::utf8>>, acc)

  defp token_offenders({:text, text}) do
    if text =~ @letters, do: [{:text, String.trim(text)}], else: []
  end

  defp token_offenders({:expr, code}), do: literal_offenders(:expr, code)

  # `<% ... %>` is code; `<%= "Text" %>` and `<%= if x, do: "A" %>` print. A
  # block opener (`<%= if x do %>`, `for`, `case`) only controls the markup.
  defp token_offenders({:erb, "=" <> code}) do
    if code =~ ~r/\bdo\s*$/ or code =~ ~r/->\s*$/ or String.trim(code) == "else",
      do: [],
      else: literal_offenders(:erb, code)
  end

  defp token_offenders({:erb, _code}), do: []

  defp token_offenders({:tag, tag}) do
    attribute_offenders(tag) ++ tab_label_offenders(tag)
  end

  defp attribute_offenders(tag) do
    for name <- @attrs,
        [{start, len}] <- Regex.scan(~r/(?<=\s)#{Regex.escape(name)}=/, tag, return: :index),
        offender <-
          attribute_value(binary_part(tag, start + len, byte_size(tag) - start - len), name) do
      offender
    end
  end

  defp attribute_value("\"" <> rest, name) do
    {value, _} = split_at(rest, "\"")
    if value =~ @letters, do: [{{:attr, name}, value}], else: []
  end

  defp attribute_value("'" <> rest, name) do
    {value, _} = split_at(rest, "'")
    if value =~ @letters, do: [{{:attr, name}, value}], else: []
  end

  defp attribute_value("{" <> rest, name) do
    {code, _} = read_braces(rest, "", 1, nil)
    literal_offenders({:attr, name}, code)
  end

  defp attribute_value(_other, _name), do: []

  defp tab_label_offenders(tag) do
    for [_, literal] <- Regex.scan(~r/\blabel:\s*"((?:[^"\\]|\\.)*)"/, tag),
        literal =~ @letters,
        do: {:tab_label, literal}
  end

  defp read_tag("", acc, _, _), do: {acc, ""}

  defp read_tag(<<q, rest::binary>>, acc, 0, nil) when q in [?", ?'],
    do: read_tag(rest, acc <> <<q>>, 0, q)

  defp read_tag(<<q, rest::binary>>, acc, d, q), do: read_tag(rest, acc <> <<q>>, d, nil)
  defp read_tag(<<?{, rest::binary>>, acc, d, nil), do: read_tag(rest, acc <> "{", d + 1, nil)

  defp read_tag(<<?}, rest::binary>>, acc, d, nil),
    do: read_tag(rest, acc <> "}", max(d - 1, 0), nil)

  defp read_tag(<<?>, rest::binary>>, acc, 0, nil), do: {acc, rest}

  defp read_tag(<<c::utf8, rest::binary>>, acc, d, q),
    do: read_tag(rest, acc <> <<c::utf8>>, d, q)

  # Quote-aware, like `split_args/5` and `skip_call/3`: a brace inside a string
  # literal is text, not structure. Counting it either ended the expression
  # early (a lone `}` flagged the rest of the string as a stray text node) or
  # swallowed the rest of the file into it (a lone `{` hid the untranslated
  # text after the expression from the scan). Every character still lands in
  # `acc` — the quote state only steers the depth counting.
  defp read_braces("", acc, _, _), do: {acc, ""}

  defp read_braces(<<?\\, c, rest::binary>>, acc, d, q) when q != nil,
    do: read_braces(rest, acc <> <<?\\, c>>, d, q)

  defp read_braces(<<?{, rest::binary>>, acc, d, nil),
    do: read_braces(rest, acc <> "{", d + 1, nil)

  defp read_braces(<<?}, rest::binary>>, acc, 1, nil), do: {acc, rest}

  defp read_braces(<<?}, rest::binary>>, acc, d, nil),
    do: read_braces(rest, acc <> "}", d - 1, nil)

  defp read_braces(<<q, rest::binary>>, acc, d, nil) when q in [?", ?'],
    do: read_braces(rest, acc <> <<q>>, d, q)

  defp read_braces(<<q, rest::binary>>, acc, d, q), do: read_braces(rest, acc <> <<q>>, d, nil)

  defp read_braces(<<c::utf8, rest::binary>>, acc, d, q),
    do: read_braces(rest, acc <> <<c::utf8>>, d, q)

  defp split_at(string, terminator) do
    case String.split(string, terminator, parts: 2) do
      [before, rest] -> {before, rest}
      [before] -> {before, ""}
    end
  end

  # ---- Elixir ----------------------------------------------------------

  defp flashes(source) do
    for rest <- calls(source, ~r/\bput_flash\(/),
        text = rest |> split_args() |> List.last() |> String.trim(),
        offender <- expression_offenders(:flash, text, source) do
      offender
    end
  end

  defp titles(source) do
    for rest <- calls(source, ~r/\bassign\((?:\s*[a-z_]\w*,)?\s*:page_(?:title|subtitle),/),
        text = rest |> split_args() |> List.first() |> String.trim(),
        offender <- expression_offenders(:page_title, text, source) do
      offender
    end
  end

  defp keyed(source) do
    for [_, key, literal] <- Regex.scan(~r/\b(label|description):\s*"((?:[^"\\]|\\.)*)"/, source),
        literal =~ @letters,
        do: {String.to_atom(key), literal}
  end

  # A literal, an `if`/`case`, or a variable assigned from one.
  defp expression_offenders(kind, text, source) do
    if text =~ ~r/^[a-z_]\w*$/ do
      case Regex.run(~r/\b#{text}\s*=\s*(.*?)(?:\n\s*\n|\z)/s, source) do
        [_, rhs] -> literal_offenders({:variable, kind}, rhs)
        nil -> []
      end
    else
      literal_offenders(kind, text)
    end
  end

  # What follows each match of `pattern`, up to the end of the source.
  defp calls(source, pattern) do
    for [{start, len}] <- Regex.scan(pattern, source, return: :index),
        do: binary_part(source, start + len, byte_size(source) - start - len)
  end

  # The top-level arguments of a call, given the text after its `(`.
  defp split_args(rest), do: split_args(rest, "", [], 0, nil)

  defp split_args("", acc, args, _, _), do: Enum.reverse([acc | args])

  defp split_args(<<q, rest::binary>>, acc, args, d, nil) when q in [?", ?'],
    do: split_args(rest, acc <> <<q>>, args, d, q)

  defp split_args(<<?\\, c, rest::binary>>, acc, args, d, q) when q != nil,
    do: split_args(rest, acc <> <<?\\, c>>, args, d, q)

  defp split_args(<<q, rest::binary>>, acc, args, d, q),
    do: split_args(rest, acc <> <<q>>, args, d, nil)

  defp split_args(<<c, rest::binary>>, acc, args, d, nil) when c in [?(, ?[, ?{],
    do: split_args(rest, acc <> <<c>>, args, d + 1, nil)

  defp split_args(<<?), _::binary>>, acc, args, 0, nil), do: Enum.reverse([acc | args])

  defp split_args(<<c, rest::binary>>, acc, args, d, nil) when c in [?), ?], ?}],
    do: split_args(rest, acc <> <<c>>, args, d - 1, nil)

  defp split_args(<<?,, rest::binary>>, acc, args, 0, nil),
    do: split_args(rest, "", [acc | args], 0, nil)

  defp split_args(<<c::utf8, rest::binary>>, acc, args, d, q),
    do: split_args(rest, acc <> <<c::utf8>>, args, d, q)

  # ---- shared ----------------------------------------------------------

  defp literal_offenders(kind, code) do
    for [_, literal] <- Regex.scan(~r/"((?:[^"\\]|\\.)*)"/, strip_gettext(code)),
        literal =~ @letters,
        do: {kind, literal}
  end

  @doc "`code` with every gettext-family call (and its arguments) removed."
  def strip_gettext(code) do
    case Regex.run(@gettext, code, return: :index) do
      nil ->
        code

      [{start, len}] ->
        before = binary_part(code, 0, start)
        rest = binary_part(code, start + len, byte_size(code) - start - len)
        before <> " " <> strip_gettext(skip_call(rest, 1, nil))
    end
  end

  defp skip_call("", _, _), do: ""
  defp skip_call(<<?\\, _, rest::binary>>, d, q) when q != nil, do: skip_call(rest, d, q)
  defp skip_call(<<q, rest::binary>>, d, nil) when q in [?", ?'], do: skip_call(rest, d, q)
  defp skip_call(<<q, rest::binary>>, d, q), do: skip_call(rest, d, nil)
  defp skip_call(<<?(, rest::binary>>, d, nil), do: skip_call(rest, d + 1, nil)
  defp skip_call(<<?), rest::binary>>, 1, nil), do: rest
  defp skip_call(<<?), rest::binary>>, d, nil), do: skip_call(rest, d - 1, nil)
  defp skip_call(<<_, rest::binary>>, d, q), do: skip_call(rest, d, q)
end
