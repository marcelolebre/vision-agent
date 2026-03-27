defmodule VisionAgent.Vision do
  @moduledoc """
  Analyzes screenshots using vision AI models.
  Handles screen understanding, element detection, and action planning.
  """

  @doc """
  Analyze a screenshot and return structured understanding.

  Options:
    - :task - what the agent is trying to accomplish
    - :previous_state - what the screen looked like before
    - :model - which model to use (default: "gpt-4o")
    - :provider - :openai or :anthropic (default: :openai)
  """
  def analyze_screen(screenshot_path, opts \\ []) do
    task = Keyword.get(opts, :task, "Describe what you see on screen")
    previous_state = Keyword.get(opts, :previous_state)
    provider = Keyword.get(opts, :provider, :openai)

    image_data = screenshot_path |> File.read!() |> Base.encode64()

    prompt = build_analysis_prompt(task, previous_state)

    case provider do
      :openai -> analyze_openai(image_data, prompt, opts)
      :anthropic -> analyze_anthropic(image_data, prompt, opts)
    end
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

    analyze_openai_multi([before_data, after_data], prompt, opts)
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

    analyze_openai(image_data, prompt, opts)
  end

  # --- OpenAI Implementation ---

  defp analyze_openai(image_data, prompt, opts) do
    model = Keyword.get(opts, :model, "gpt-4o")

    body = %{
      model: model,
      messages: [
        %{
          role: "user",
          content: [
            %{type: "text", text: prompt},
            %{
              type: "image_url",
              image_url: %{url: "data:image/png;base64,#{image_data}", detail: "high"}
            }
          ]
        }
      ],
      max_tokens: 4096,
      temperature: 0.1
    }

    case Req.post("https://api.openai.com/v1/chat/completions",
           json: body,
           headers: [{"authorization", "Bearer #{api_key(:openai)}"}],
           receive_timeout: 60_000
         ) do
      {:ok, %{status: 200, body: %{"choices" => [%{"message" => %{"content" => content}} | _]}}} ->
        parse_json_response(content)

      {:ok, %{status: status, body: body}} ->
        {:error, "OpenAI API error #{status}: #{inspect(body)}"}

      {:error, reason} ->
        {:error, "Request failed: #{inspect(reason)}"}
    end
  end

  defp analyze_openai_multi(images_data, prompt, opts) do
    model = Keyword.get(opts, :model, "gpt-4o")

    image_contents =
      images_data
      |> Enum.with_index()
      |> Enum.flat_map(fn {data, i} ->
        label = if i == 0, do: "BEFORE", else: "AFTER"

        [
          %{type: "text", text: "#{label} screenshot:"},
          %{
            type: "image_url",
            image_url: %{url: "data:image/png;base64,#{data}", detail: "high"}
          }
        ]
      end)

    body = %{
      model: model,
      messages: [
        %{
          role: "user",
          content: [%{type: "text", text: prompt} | image_contents]
        }
      ],
      max_tokens: 4096,
      temperature: 0.1
    }

    case Req.post("https://api.openai.com/v1/chat/completions",
           json: body,
           headers: [{"authorization", "Bearer #{api_key(:openai)}"}],
           receive_timeout: 60_000
         ) do
      {:ok, %{status: 200, body: %{"choices" => [%{"message" => %{"content" => content}} | _]}}} ->
        parse_json_response(content)

      {:ok, %{status: status, body: body}} ->
        {:error, "OpenAI API error #{status}: #{inspect(body)}"}

      {:error, reason} ->
        {:error, "Request failed: #{inspect(reason)}"}
    end
  end

  # --- Anthropic Implementation ---

  defp analyze_anthropic(image_data, prompt, opts) do
    model = Keyword.get(opts, :model, "claude-sonnet-4-20250514")

    body = %{
      model: model,
      max_tokens: 4096,
      messages: [
        %{
          role: "user",
          content: [
            %{
              type: "image",
              source: %{type: "base64", media_type: "image/png", data: image_data}
            },
            %{type: "text", text: prompt}
          ]
        }
      ]
    }

    case Req.post("https://api.anthropic.com/v1/messages",
           json: body,
           headers: [
             {"x-api-key", api_key(:anthropic)},
             {"anthropic-version", "2023-06-01"}
           ],
           receive_timeout: 60_000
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
    # Strip markdown code fences if present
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

  defp api_key(:openai) do
    System.get_env("OPENAI_API_KEY") ||
      raise "OPENAI_API_KEY environment variable not set"
  end

  defp api_key(:anthropic) do
    System.get_env("ANTHROPIC_API_KEY") ||
      raise "ANTHROPIC_API_KEY environment variable not set"
  end
end
