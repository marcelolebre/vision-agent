defmodule VisionAgent.Workflow do
  @moduledoc """
  A learned workflow — a sequence of steps the agent can replay.
  Built from video demonstrations via the training pipeline.
  """

  defstruct [
    :id,
    :name,
    :description,
    :created_at,
    steps: [],
    metadata: %{}
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          created_at: DateTime.t(),
          steps: [step()],
          metadata: map()
        }

  @type step :: %{
          order: integer(),
          description: String.t(),
          action: action(),
          precondition: String.t(),
          postcondition: String.t(),
          screenshot_before: String.t() | nil,
          screenshot_after: String.t() | nil,
          wait_ms: integer(),
          confidence: float()
        }

  @type action :: %{
          type: :click | :double_click | :right_click | :type | :shortcut | :press_key,
          coordinates: %{x: integer(), y: integer()} | nil,
          text: String.t() | nil,
          keys: [String.t()] | nil
        }

  @doc "Create a new empty workflow"
  def new(name, description \\ "") do
    %__MODULE__{
      id: generate_id(),
      name: name,
      description: description,
      created_at: DateTime.utc_now(),
      steps: []
    }
  end

  @doc "Add a step to the workflow"
  def add_step(%__MODULE__{} = workflow, step) do
    step = Map.put(step, :order, length(workflow.steps) + 1)
    %{workflow | steps: workflow.steps ++ [step]}
  end

  @doc "Save workflow to disk as JSON"
  def save(%__MODULE__{} = workflow, dir \\ "priv/workflows") do
    File.mkdir_p!(dir)
    path = Path.join(dir, "#{workflow.id}.json")

    data = %{
      id: workflow.id,
      name: workflow.name,
      description: workflow.description,
      created_at: DateTime.to_iso8601(workflow.created_at),
      steps: workflow.steps,
      metadata: workflow.metadata
    }

    case File.write(path, Jason.encode!(data, pretty: true)) do
      :ok -> {:ok, path}
      error -> error
    end
  end

  @doc "Load workflow from disk"
  def load(workflow_id, dir \\ "priv/workflows") do
    path = Path.join(dir, "#{workflow_id}.json")

    with {:ok, content} <- File.read(path),
         {:ok, data} <- Jason.decode(content) do
      {:ok,
       %__MODULE__{
         id: data["id"],
         name: data["name"],
         description: data["description"],
         created_at: parse_datetime(data["created_at"]),
         steps: data["steps"],
         metadata: data["metadata"] || %{}
       }}
    end
  end

  @doc "List all saved workflows"
  def list(dir \\ "priv/workflows") do
    case File.ls(dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".json"))
        |> Enum.map(fn file ->
          path = Path.join(dir, file)
          {:ok, content} = File.read(path)
          {:ok, data} = Jason.decode(content)
          %{id: data["id"], name: data["name"], steps: length(data["steps"] || [])}
        end)

      {:error, _} ->
        []
    end
  end

  defp generate_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end
end
