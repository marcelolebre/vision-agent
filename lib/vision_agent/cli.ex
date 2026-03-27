defmodule VisionAgent.CLI do
  @moduledoc """
  Command-line interface for the Vision Agent.

  Usage:
    # Learn from a video
    mix vision.learn path/to/video.mov --task "Create two folders and rename them"

    # List learned workflows
    mix vision.list

    # Execute a workflow (dry run)
    mix vision.execute <workflow_id> --dry-run

    # Execute a workflow (for real)
    mix vision.execute <workflow_id>
  """

  alias VisionAgent.Training.LearnFromVideo
  alias VisionAgent.{Workflow, Executor}

  def learn(video_path, opts) do
    IO.puts("🎬 Learning from video: #{video_path}")
    IO.puts("📋 Task: #{opts[:task]}")
    IO.puts("")

    case LearnFromVideo.learn_and_save(video_path, opts) do
      {:ok, workflow} ->
        IO.puts("")
        IO.puts("✅ Successfully learned workflow!")
        IO.puts("   ID: #{workflow.id}")
        IO.puts("   Name: #{workflow.name}")
        IO.puts("   Steps: #{length(workflow.steps)}")
        IO.puts("")
        print_steps(workflow.steps)
        {:ok, workflow}

      {:error, reason} ->
        IO.puts("❌ Failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  def list do
    workflows = Workflow.list()

    if Enum.empty?(workflows) do
      IO.puts("No workflows learned yet. Use `mix vision.learn` to teach the agent.")
    else
      IO.puts("📚 Learned Workflows:")
      IO.puts("")

      Enum.each(workflows, fn wf ->
        IO.puts("  #{wf.id}  #{wf.name} (#{wf.steps} steps)")
      end)
    end
  end

  def execute(workflow_id, opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)

    case Workflow.load(workflow_id) do
      {:ok, workflow} ->
        IO.puts("▶️  Executing: #{workflow.name}")
        if dry_run, do: IO.puts("   (DRY RUN — no actions will be performed)")
        IO.puts("")

        Executor.execute(workflow,
          dry_run: dry_run,
          on_step: fn step, result ->
            confidence = get_in(result, [:verification, :confidence]) || 0
            status = if confidence > 0.7, do: "✅", else: "⚠️"
            IO.puts("  #{status} Step #{step[:order]}: #{step[:description]} (confidence: #{Float.round(confidence, 2)})")
          end
        )

      {:error, reason} ->
        IO.puts("❌ Workflow not found: #{inspect(reason)}")
    end
  end

  defp print_steps(steps) do
    IO.puts("Steps learned:")

    Enum.each(steps, fn step ->
      action_desc =
        case step[:action] do
          %{type: :click, coordinates: %{x: x, y: y}} -> "click at (#{x}, #{y})"
          %{type: :double_click, coordinates: %{x: x, y: y}} -> "double-click at (#{x}, #{y})"
          %{type: :right_click, coordinates: %{x: x, y: y}} -> "right-click at (#{x}, #{y})"
          %{type: :type, text: text} -> "type '#{text}'"
          %{type: :shortcut, keys: keys} -> "shortcut #{Enum.join(keys, "+")}"
          %{type: :press_key, keys: keys} -> "press #{Enum.join(keys, "+")}"
          _ -> "unknown"
        end

      confidence = step[:confidence] || 0
      IO.puts("  #{step[:order]}. #{step[:description]} → #{action_desc} (confidence: #{Float.round(confidence, 2)})")
    end)
  end
end
