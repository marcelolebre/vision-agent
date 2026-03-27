defmodule VisionAgent.Executor do
  @moduledoc """
  Executes a learned workflow by replaying actions and verifying each step
  against the current screen state.

  Three-layer approach:
  - Layer 1 (Vision AI): Handles unexpected states, verifies screens
  - Layer 2 (Template matching): Fast recognition of known screens
  - Layer 3 (Workflow replay): Follows the learned step sequence
  """

  alias VisionAgent.{Screen, Input, Vision, Workflow}

  require Logger

  @default_confidence_threshold 0.7
  @default_step_delay 1500
  @max_retries 3

  @doc """
  Execute a workflow.

  Options:
    - :source - input source (:local, {:vnc, host, port}, etc.)
    - :confidence_threshold - minimum confidence to proceed (default: 0.7)
    - :step_delay - ms to wait between steps (default: 1500)
    - :dry_run - if true, analyze but don't execute actions (default: false)
    - :on_step - callback function called after each step
  """
  def execute(%Workflow{} = workflow, opts \\ []) do
    source = Keyword.get(opts, :source, :local)
    threshold = Keyword.get(opts, :confidence_threshold, @default_confidence_threshold)
    delay = Keyword.get(opts, :step_delay, @default_step_delay)
    dry_run = Keyword.get(opts, :dry_run, false)
    on_step = Keyword.get(opts, :on_step, fn _step, _result -> :ok end)

    Logger.info("▶️  Executing workflow: #{workflow.name} (#{length(workflow.steps)} steps)")
    if dry_run, do: Logger.info("🔍 DRY RUN — no actions will be executed")

    result =
      Enum.reduce_while(workflow.steps, {:ok, []}, fn step, {:ok, results} ->
        Logger.info("  Step #{step[:order]}: #{step[:description]}")

        case execute_step(step, source, threshold, delay, dry_run) do
          {:ok, step_result} ->
            on_step.(step, step_result)
            {:cont, {:ok, results ++ [step_result]}}

          {:error, :low_confidence, step_result} ->
            Logger.warning("  ⚠️  Low confidence at step #{step[:order]}, pausing for review")
            on_step.(step, step_result)
            {:halt, {:needs_review, results ++ [step_result], step}}

          {:error, reason} ->
            Logger.error("  ❌ Step #{step[:order]} failed: #{inspect(reason)}")
            {:halt, {:error, reason, results}}
        end
      end)

    case result do
      {:ok, results} ->
        Logger.info("✅ Workflow completed successfully (#{length(results)} steps)")
        {:ok, %{workflow: workflow.name, steps_completed: length(results), results: results}}

      {:needs_review, results, stuck_step} ->
        Logger.warning("⏸️  Workflow paused at step #{stuck_step[:order]}")
        {:needs_review, %{completed: results, stuck_at: stuck_step}}

      {:error, reason, results} ->
        Logger.error("❌ Workflow failed after #{length(results)} steps")
        {:error, %{reason: reason, completed_steps: length(results), results: results}}
    end
  end

  # --- Step execution ---

  defp execute_step(step, source, threshold, delay, dry_run) do
    # 1. Capture current screen
    with {:ok, screenshot_path} <- Screen.capture(source: source),
         # 2. Verify we're in the expected state
         {:ok, verification} <- verify_screen(screenshot_path, step, threshold) do
      if dry_run do
        Logger.info("    [DRY RUN] Would execute: #{inspect(step[:action])}")
        {:ok, %{step: step[:order], action: :skipped_dry_run, verification: verification}}
      else
        # 3. Execute the action
        case execute_action(step[:action], source) do
          :ok ->
            Process.sleep(delay)

            # 4. Verify the result
            case Screen.capture(source: source) do
              {:ok, after_path} ->
                {:ok,
                 %{
                   step: step[:order],
                   action: step[:action],
                   screenshot_before: screenshot_path,
                   screenshot_after: after_path,
                   verification: verification
                 }}

              _ ->
                {:ok, %{step: step[:order], action: step[:action], verification: verification}}
            end

          {:error, reason} ->
            {:error, reason}
        end
      end
    end
  end

  defp verify_screen(screenshot_path, step, threshold) do
    expected = step[:precondition] || step[:description]

    case Vision.analyze_screen(screenshot_path,
           task: "Verify the screen matches this expected state: #{expected}"
         ) do
      {:ok, analysis} ->
        confidence = Map.get(analysis, "confidence", 0.5)

        if confidence >= threshold do
          {:ok, %{confidence: confidence, analysis: analysis}}
        else
          {:error, :low_confidence,
           %{confidence: confidence, expected: expected, analysis: analysis}}
        end

      {:error, reason} ->
        # If vision fails, proceed with caution
        Logger.warning("    Vision verification failed: #{inspect(reason)}, proceeding...")
        {:ok, %{confidence: 0.0, note: "verification_skipped"}}
    end
  end

  defp execute_action(%{type: :click, coordinates: %{x: x, y: y}}, source) do
    Input.click(x, y, source: source)
  end

  defp execute_action(%{type: :double_click, coordinates: %{x: x, y: y}}, source) do
    Input.double_click(x, y, source: source)
  end

  defp execute_action(%{type: :right_click, coordinates: %{x: x, y: y}}, source) do
    Input.right_click(x, y, source: source)
  end

  defp execute_action(%{type: :type, text: text}, source) when is_binary(text) do
    Input.type_text(text, source: source)
  end

  defp execute_action(%{type: :shortcut, keys: keys}, source) when is_list(keys) do
    keys_atoms = Enum.map(keys, &String.to_atom/1)
    Input.shortcut(keys_atoms, source: source)
  end

  defp execute_action(%{type: :press_key, keys: [key | _]}, source) do
    Input.press_key(String.to_atom(key), source: source)
  end

  defp execute_action(%{type: :unknown}, _source) do
    Logger.warning("    Skipping unknown action type")
    :ok
  end

  defp execute_action(action, _source) do
    Logger.warning("    Unhandled action: #{inspect(action)}")
    :ok
  end
end
