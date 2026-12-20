defmodule PhoenixKitUserConnections.Gettext do
  @moduledoc """
  Gettext backend of the Connections module: its admin page, the user-facing
  "My Connections" page, the admin tab label and the Modules-page card.

  Two kinds of string reach core's pages through it: the admin tab label
  (`gettext_noop/1` + `gettext_backend:`, which core translates with this
  backend) and the Modules-page card, whose stat labels (`module_stats/0`) and
  permission description (`permission_metadata/0`) are translated in the
  function because core looks them up in its own catalogue. The permission
  *label* stays a plain string so core's wider catalogue covers it.

  The catalogues live in `priv/gettext/<locale>/LC_MESSAGES/default.po`
  (`en`, `et`, `ru`, `uk`, `de`, `fr`). After adding or changing a string run
  `mix gettext.extract --merge --on-obsolete delete` (a plain `--merge` keeps a
  removed string as a `#~` entry, which the gettext test refuses) and translate
  the new entries in every locale but `en`.
  """

  use Gettext.Backend, otp_app: :phoenix_kit_user_connections
end
