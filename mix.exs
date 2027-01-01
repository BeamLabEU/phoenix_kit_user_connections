defmodule PhoenixKitUserConnections.MixProject do
  use Mix.Project

  @version "0.6.0"
  @source_url "https://github.com/BeamLabEU/phoenix_kit_user_connections"

  def project do
    [
      app: :phoenix_kit_user_connections,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Hex
      description:
        "User connections module for PhoenixKit — follows, mutual connections, and blocking",
      package: package(),

      # Dialyzer
      dialyzer: [plt_add_apps: [:phoenix_kit]],

      # Docs
      name: "PhoenixKitUserConnections",
      source_url: @source_url,
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger, :gettext, :phoenix_kit]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp aliases do
    [
      quality: ["format", "credo --strict", "dialyzer"],
      "quality.ci": ["format --check-formatted", "credo --strict", "dialyzer"],
      precommit: [
        "compile --force --warnings-as-errors",
        # Extraction forces a second compile; a fresh VM keeps the first
        # compile's protocol consolidation out of it.
        "cmd mix gettext.extract --check-up-to-date",
        "deps.unlock --check-unused",
        # Scan for retired Hex deps. Run via `cmd` so Hex bootstraps in a fresh
        # process — the hex.* archive tasks aren't resolvable via Mix.Task.run
        # inside an alias.
        "cmd mix hex.audit",
        "quality.ci"
      ]
    ]
  end

  defp deps do
    [
      # PhoenixKit provides the Module behaviour and Settings API.
      # Floor 3.15.0 (the first core with `ModuleChain`, the migration version
      # reader), ceiling open through every core 3.x. Compound form, never
      # a three-segment `~>`, which would pin a single core minor (see
      # test/core_pin_conformance_test.exs).
      {:phoenix_kit, ">= 3.15.0 and < 4.0.0"},

      # LiveView is needed for the admin pages.
      {:phoenix_live_view, "~> 1.1"},

      # The module's own gettext backend (PhoenixKitUserConnections.Gettext).
      {:gettext, "~> 1.0"},

      # Optional: add ex_doc for generating documentation
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},

      # Code quality
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url},
      # `priv` carries the gettext catalogues: without it a Hex consumer sees
      # the English msgid for every string.
      files: ~w(lib priv .formatter.exs mix.exs README.md CHANGELOG.md LICENSE)
    ]
  end

  defp docs do
    [
      main: "PhoenixKitUserConnections",
      source_ref: @version
    ]
  end
end
