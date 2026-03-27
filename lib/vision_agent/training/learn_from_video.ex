defmodule VisionAgent.Training.LearnFromVideo do
  @moduledoc """
  The core teaching pipeline.

  Takes a video of a human performing a task, extracts frames,
  analyzes transitions with vision AI, and builds a reusable Workflow.

  Usage:
    {:ok, workflow} = LearnFromVideo.learn("videos/create_folders.mov",
      task: "Create two folders on macOS desktop and rename them"
    )
  """

  alias VisionAgent.{Video, Vision, Workflow}

  require Logger

  @doc """
  Learn a workflow from a demonstration video.

  Options:
    - :task - description of what the video demonstrates (required)
    - :fps - frame extraction rate (default: 2)
    - :use_keyframes - use scene detection instead of fixed fps (default: false)
    - :keyframe_threshold - scene change sensitivity (default: 0.3)
    - :model - vision model to use (default: "gpt-4o")
    - :provider - :openai or :anthropic (default: :openai)
    - :name - workflow name (default: derived from task)
  """
  def learn(video_path, opts \\ []) do
    task = Keyword.fetch!(opts, :task)
    name = Keyword.get(opts, :name, task)
    use_keyframes = Keyword.get(opts, :use_keyframes, false)

    Logger.info("🎬 Starting learning from video: #{video_path}")
    Logger.info("📋 Task: #{task}")

    with {:ok, frames_data} <- extract(video_path, use_keyframes, opts),
         {:ok, steps} <- analyze_all_transitions(frames_data.frames, task, opts),
         {:ok, workflow} <- build_workflow(name, task, steps, frames_data) do
      Logger.info("✅ Learned workflow '#{name}' with #{length(workflow.steps)} steps")
      {:ok, workflow}
    end
  end

  @doc """
  Learn from video and save the workflow to disk.
  """
  def learn_and_save(video_path, opts \\ []) do
    with {:ok, workflow} <- learn(video_path, opts) do
      Workflow.save(workflow)
      {:ok, workflow}
    end
  end

  # --- Step 1: Extract frames ---

  defp extract(video_path, true, opts) do
    threshold = Keyword.get(opts, :keyframe_threshold, 0.3)
    Logger.info("🔍 Extracting keyframes (threshold: #{threshold})...")
    Video.extract_keyframes(video_path, threshold: threshold)
  end

  defp extract(video_path, false, opts) do
    fps = Keyword.get(opts, :fps, 2)
    Logger.info("🎞️  Extracting frames at #{fps} fps...")
    Video.extract_frames(video_path, fps: fps)
  end

  # --- Step 2: Analyze transitions between consecutive frames ---

  defp analyze_all_transitions(frames, task, opts) when length(frames) < 2 do
    {:error, "Need at least 2 frames to analyze transitions, got #{length(frames)}"}
  end

  defp analyze_all_transitions(frames, task, opts) do
    Logger.info("🧠 Analyzing #{length(frames) - 1} transitions...")

    pairs = Enum.zip(Enum.drop(frames, -1), Enum.drop(frames, 1))

    steps =
      pairs
      |> Enum.with_index(1)
      |> Enum.map(fn {{before_frame, after_frame}, index} ->
        Logger.info("  Analyzing transition #{index}/#{length(pairs)}...")

        case Vision.analyze_transition(before_frame, after_frame,
               context: %{task: task, step_number: index, total_steps: length(pairs)}
             ) do
          {:ok, analysis} ->
            %{
              order: index,
              description: analysis["action_taken"] || "Step #{index}",
              action: parse_action(analysis["action_details"]),
              precondition: analysis["screen_before"] || "",
              postcondition: analysis["screen_after"] || "",
              screenshot_before: before_frame,
              screenshot_after: after_frame,
              wait_ms: 1000,
              confidence: Map.get(analysis, "confidence", 0.5),
              raw_analysis: analysis
            }

          {:error, reason} ->
            Logger.warning("  ⚠️  Failed to analyze transition #{index}: #{inspect(reason)}")

            %{
              order: index,
              description: "Unknown step #{index}",
              action: %{type: :unknown},
              precondition: "",
              postcondition: "",
              screenshot_before: before_frame,
              screenshot_after: after_frame,
              wait_ms: 1000,
              confidence: 0.0,
              error: inspect(reason)
            }
        end
      end)

    {:ok, steps}
  end

  # --- Step 3: Build the workflow ---

  defp build_workflow(name, task, steps, frames_data) do
    workflow =
      %Workflow{
        Workflow.new(name, task)
        | steps: steps,
          metadata: %{
            source_type: :video,
            frame_count: frames_data.count,
            frames_dir: frames_data.output_dir,
            learned_at: DateTime.utc_now() |> DateTime.to_iso8601()
          }
      }

    {:ok, workflow}
  end

  # --- Helpers ---

  defp parse_action(nil), do: %{type: :unknown}

  defp parse_action(details) when is_map(details) do
    %{
      type: parse_action_type(details["type"]),
      coordinates: parse_coordinates(details["coordinates"]),
      text: details["text"],
      keys: details["keys"]
    }
  end

  defp parse_action(_), do: %{type: :unknown}

  defp parse_action_type("click"), do: :click
  defp parse_action_type("double_click"), do: :double_click
  defp parse_action_type("right_click"), do: :right_click
  defp parse_action_type("type"), do: :type
  defp parse_action_type("shortcut"), do: :shortcut
  defp parse_action_type("key"), do: :press_key
  defp parse_action_type(_), do: :unknown

  defp parse_coordinates(%{"x" => x, "y" => y}), do: %{x: x, y: y}
  defp parse_coordinates(_), do: nil
end
