defmodule VisionAgent.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Web endpoint
      VisionAgentWeb.Endpoint,
      # Workflow registry
      {Registry, keys: :unique, name: VisionAgent.WorkflowRegistry},
      # Task supervisor for async work
      {Task.Supervisor, name: VisionAgent.TaskSupervisor}
    ]

    opts = [strategy: :one_for_one, name: VisionAgent.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
