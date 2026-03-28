defmodule VisionAgent.Vision do
  @moduledoc """
  Analyzes screenshots using Claude Vision (Anthropic).
  Handles screen understanding, element detection, and action planning.
  """

  @default_model "claude-sonnet-4-20250514"

  @doc """
  Analyze a screenshot and return structured understanding.

  Options:
    - :task - what the agent is trying to accomplish
    - :previous_state - what the screen looked like before
    - :model - which model to use (default: claude-sonnet-4-20250514)
  """
  def analyze_screen(screenshot_path, opts \\ []) do
    task = Keyword.get(opts, :task, "Describe what you see on screen")
    previous_state = Keyword.get(opts, :previous_state)

    image_data = screenshot_path |> File.read!() |> Base.encode64()
    prompt = build_analysis_prompt(task, previous_state)

    call_anthropic(prompt, [image_data], opts)
  end

  @doc """
  Analyze a transition between two screenshots.
  Returns what action was taken and what changed.
  """
  def analyze_transition(before_path, after_path, opts \\ []) do
    before_data = before_path |> File.read!() |> Base.encode64()
    after_data = after_path |> File.read!() |> Base.encode64()
    context = Keyword.get(opts, :context, %{})

    prompt = """
    You are analyzing two consecutive screenshots from a desktop application.

    Context: #{Jason.encode!(context)}

    Compare the BEFORE and AFTER screenshots and return a JSON object:
    {
      "screen_before": "description of the screen before",
      "screen_after": "description of the screen after",
      "action_taken": "what user action caused the change (click, type, shortcut, etc.)",
      "action_details": {
        "type": "click|type|shortcut|right_click|double_click",
        "coordinates": {"x": 0, "y": 0},
        "text": "typed text if applicable",
        "keys": ["modifier", "key"]
      },
      "changes": ["list of what changed between screenshots"],
      "current_state": "summary of where we are now"
    }

    Return ONLY valid JSON, no markdown.
    """

    call_anthropic(prompt, [before_data, after_data], opts)
  end

  @doc """
  Given a screenshot and a desired action, determine the exact input to execute.
  """
  def plan_action(screenshot_path, desired_action, opts \\ []) do
    image_data = screenshot_path |> File.read!() |> Base.encode64()

    prompt = """
    You are an AI that controls a computer by looking at screenshots.

    DESIRED ACTION: #{desired_action}

    Look at the screenshot and determine the exact input needed.
    Return a JSON object:
    {
      "action_type": "click|double_click|right_click|type|shortcut|press_key",
      "coordinates": {"x": 0, "y": 0},
      "text": "text to type if applicable",
      "keys": ["keys to press"],
      "reasoning": "why this action achieves the goal",
      "confidence": 0.95,
      "expected_result": "what should happen after this action"
    }

    Return ONLY valid JSON, no markdown.
    Important: coordinates must be precise pixel positions on screen.
    """

    call_anthropic(prompt, [image_data], opts)
  end

  # --- Anthropic API ---

  defp call_anthropic(prompt, images_data, opts) do
    model = Keyword.get(opts, :model, @default_model)

    image_content =
      images_data
      |> Enum.with_index()
      |> Enum.flat_map(fn {data, i} ->
        label =
          case {length(images_data), i} do
            {1, _} -> nil
            {_, 0} -> "BEFORE"
            {_, _} -> "AFTER"
          end

        maybe_label = if label, do: [%{type: "text", text: "#{label} screenshot:"}], else: []

        maybe_label ++
          [
            %{
              type: "image",
              source: %{type: "base64", media_type: "image/png", data: data}
            }
          ]
      end)

    body = %{
      model: model,
      max_tokens: 4096,
      messages: [
        %{
          role: "user",
          content: image_content ++ [%{type: "text", text: prompt}]
        }
      ]
    }

    case Req.post("https://api.anthropic.com/v1/messages",
           json: body,
           headers: [
             {"x-api-key", api_key()},
             {"anthropic-version", "2023-06-01"}
           ],
           receive_timeout: 120_000
         ) do
      {:ok, %{status: 200, body: %{"content" => [%{"text" => content} | _]}}} ->
        parse_json_response(content)

      {:ok, %{status: status, body: body}} ->
        {:error, "Anthropic API error #{status}: #{inspect(body)}"}

      {:error, reason} ->
        {:error, "Request failed: #{inspect(reason)}"}
    end
  end

  # --- Helpers ---

  defp build_analysis_prompt(task, nil) do
    """
    You are analyzing a desktop screenshot. Your task: #{task}

    Return a JSON object:
    {
      "screen_description": "what application/window is visible",
      "visible_elements": [
        {"type": "button|field|menu|icon|text", "label": "name", "coordinates": {"x": 0, "y": 0}, "state": "enabled|disabled|selected"}
      ],
      "current_state": "summary of the current UI state",
      "suggested_next_action": "what to do next to accomplish the task",
      "confidence": 0.95
    }

    Return ONLY valid JSON, no markdown.
    """
  end

  defp build_analysis_prompt(task, previous_state) do
    """
    You are analyzing a desktop screenshot. Your task: #{task}
    Previous screen state: #{previous_state}

    Return a JSON object:
    {
      "screen_description": "what application/window is visible",
      "visible_elements": [
        {"type": "button|field|menu|icon|text", "label": "name", "coordinates": {"x": 0, "y": 0}, "state": "enabled|disabled|selected"}
      ],
      "current_state": "summary of the current UI state",
      "what_changed": "what changed since the previous state",
      "suggested_next_action": "what to do next to accomplish the task",
      "confidence": 0.95
    }

    Return ONLY valid JSON, no markdown.
    """
  end

  defp parse_json_response(content) do
    cleaned =
      content
      |> String.trim()
      |> String.replace(~r/^```json\n?/, "")
      |> String.replace(~r/\n?```$/, "")
      |> String.trim()

    case Jason.decode(cleaned) do
      {:ok, parsed} -> {:ok, parsed}
      {:error, _} -> {:ok, %{"raw_response" => content}}
    end
  end

  defp api_key do
    System.get_env("ANTHROPIC_API_KEY") ||
      raise "ANTHROPIC_API_KEY environment variable not set"
  end
end
