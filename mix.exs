defmodule VisionAgent.MixProject do
  use Mix.Project

  def project do
    [
      app: :vision_agent,
      version: "0.1.0",
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      description: "AI agent that learns to operate software by watching demonstrations"
    ]
  end

  def application do
    [
      extra_applications: [:logger, :runtime_tools],
      mod: {VisionAgent.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Web framework
      {:phoenix, "~> 1.7"},
      {:phoenix_live_view, "~> 1.0"},
      {:phoenix_html, "~> 4.0"},
      {:jason, "~> 1.4"},
      {:plug_cowboy, "~> 2.7"},

      # AI / Vision
      {:req, "~> 0.5"},

      # Image processing
      {:image, "~> 0.54"},

      # Video processing (frame extraction)
      # Uses ffmpeg via System.cmd

      # File watching
      {:file_system, "~> 1.0"},

      # Testing
      {:ex_machina, "~> 2.8", only: :test},
      {:mox, "~> 1.1", only: :test}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      test: ["test"]
    ]
  end
end
