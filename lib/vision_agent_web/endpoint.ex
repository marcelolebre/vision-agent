defmodule VisionAgentWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :vision_agent

  socket "/live", Phoenix.LiveView.Socket

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug VisionAgentWeb.Router
end
