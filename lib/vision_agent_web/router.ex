defmodule VisionAgentWeb.Router do
  use Phoenix.Router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api", VisionAgentWeb do
    pipe_through :api

    # Workflow management
    get "/workflows", WorkflowController, :index
    get "/workflows/:id", WorkflowController, :show
    post "/workflows/learn", WorkflowController, :learn
    post "/workflows/:id/execute", WorkflowController, :execute
    delete "/workflows/:id", WorkflowController, :delete
  end
end
