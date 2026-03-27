import Config

config :vision_agent, VisionAgentWeb.Endpoint,
  http: [port: 4002],
  server: false

config :logger, level: :warning
