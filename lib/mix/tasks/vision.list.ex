defmodule Mix.Tasks.Vision.List do
  @moduledoc "List all learned workflows"
  use Mix.Task

  @shortdoc "List learned workflows"

  @impl Mix.Task
  def run(_args) do
    Mix.Task.run("app.start")
    VisionAgent.CLI.list()
  end
end
