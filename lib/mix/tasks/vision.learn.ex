defmodule Mix.Tasks.Vision.Learn do
  @moduledoc "Learn a workflow from a demonstration video"
  use Mix.Task

  @shortdoc "Learn from a video demonstration"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [video_path | _], _} =
      OptionParser.parse(args,
        strict: [
          task: :string,
          name: :string,
          fps: :integer,
          keyframes: :boolean,
          model: :string
        ]
      )

    task = Keyword.get(opts, :task) || raise "Missing --task option"

    VisionAgent.CLI.learn(video_path, [
      task: task,
      name: Keyword.get(opts, :name, task),
      fps: Keyword.get(opts, :fps, 2),
      use_keyframes: Keyword.get(opts, :keyframes, false),
      model: Keyword.get(opts, :model, "claude-sonnet-4-20250514")
    ])
  end
end
