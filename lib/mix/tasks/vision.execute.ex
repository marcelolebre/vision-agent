defmodule Mix.Tasks.Vision.Execute do
  @moduledoc "Execute a learned workflow"
  use Mix.Task

  @shortdoc "Execute a learned workflow"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [workflow_id | _], _} =
      OptionParser.parse(args,
        strict: [
          dry_run: :boolean
        ]
      )

    dry_run = Keyword.get(opts, :dry_run, true)
    VisionAgent.CLI.execute(workflow_id, dry_run: dry_run)
  end
end
