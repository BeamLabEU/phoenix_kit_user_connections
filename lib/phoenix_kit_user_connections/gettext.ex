defmodule PhoenixKitUserConnections.Gettext do
  @moduledoc """
  Gettext backend of the Connections module: its admin page, the user-facing
  "My Connections" page, the admin tab label and the permission label.

  The catalogues live in `priv/gettext/<locale>/LC_MESSAGES/default.po`
  (`en`, `et`, `ru`, `uk`, `de`, `fr`). After adding or changing a string run
  `mix gettext.extract --merge` and translate the new entries in every locale.
  """

  use Gettext.Backend, otp_app: :phoenix_kit_user_connections
end
