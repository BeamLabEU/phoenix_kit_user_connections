defmodule PhoenixKitUserConnections.Test.PageRender do
  @moduledoc false
  # Renders the two pages from plain assigns, in a locale of this module's
  # backend, for the translation tests.

  import Phoenix.LiveViewTest, only: [rendered_to_string: 1]

  alias PhoenixKitUserConnections.Gettext, as: Backend
  alias PhoenixKitUserConnections.Web.Connections
  alias PhoenixKitUserConnections.Web.UserConnections

  def user(n), do: %{uuid: "00000000-0000-0000-0000-00000000000#{n}", email: "u#{n}@example.com"}

  def user_assigns(tab, extra \\ %{}) do
    Map.merge(
      %{
        __changed__: nil,
        flash: %{},
        page_title: "t",
        page_subtitle: "s",
        current_user: user(1),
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

  def render_user(locale, assigns) do
    Gettext.put_locale(Backend, locale)
    rendered_to_string(UserConnections.render(assigns))
  end

  def render_admin(locale) do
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
end
