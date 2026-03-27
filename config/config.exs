import Config

config :vision_agent, VisionAgentWeb.Endpoint,
  url: [host: "localhost"],
  http: [port: 4000],
  secret_key_base: :crypto.strong_rand_bytes(64) |> Base.encode64(),
  server: true,
  render_errors: [formats: [json: VisionAgentWeb.ErrorJSON]]

config :vision_agent,
  openai_model: "gpt-4o",
  anthropic_model: "claude-sonnet-4-20250514",
  confidence_threshold: 0.7,
  step_delay_ms: 1500

config :logger, :console,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

config :phoenix, :json_library, Jason

import_config "#{config_env()}.exs"
