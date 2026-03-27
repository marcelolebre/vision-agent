defmodule VisionAgentWeb.WorkflowController do
  use Phoenix.Controller, formats: [:json]

  alias VisionAgent.{Workflow, Executor}
  alias VisionAgent.Training.LearnFromVideo

  def index(conn, _params) do
    workflows = Workflow.list()
    json(conn, %{workflows: workflows})
  end

  def show(conn, %{"id" => id}) do
    case Workflow.load(id) do
      {:ok, workflow} ->
        json(conn, %{workflow: serialize_workflow(workflow)})

      {:error, reason} ->
        conn |> put_status(404) |> json(%{error: "Workflow not found: #{inspect(reason)}"})
    end
  end

  def learn(conn, %{"video_path" => video_path, "task" => task} = params) do
    opts = [
      task: task,
      name: Map.get(params, "name", task),
      fps: Map.get(params, "fps", 2) |> ensure_number(),
      use_keyframes: Map.get(params, "use_keyframes", false),
      model: Map.get(params, "model", "gpt-4o")
    ]

    # Run learning asynchronously
    task_ref =
      Task.Supervisor.async(VisionAgent.TaskSupervisor, fn ->
        LearnFromVideo.learn_and_save(video_path, opts)
      end)

    case Task.await(task_ref, 300_000) do
      {:ok, workflow} ->
        json(conn, %{
          status: "learned",
          workflow: serialize_workflow(workflow)
        })

      {:error, reason} ->
        conn |> put_status(422) |> json(%{error: "Learning failed: #{inspect(reason)}"})
    end
  end

  def execute(conn, %{"id" => id} = params) do
    dry_run = Map.get(params, "dry_run", true)

    with {:ok, workflow} <- Workflow.load(id) do
      case Executor.execute(workflow, dry_run: dry_run) do
        {:ok, result} ->
          json(conn, %{status: "completed", result: result})

        {:needs_review, result} ->
          json(conn, %{status: "needs_review", result: result})

        {:error, result} ->
          conn |> put_status(422) |> json(%{status: "failed", result: result})
      end
    else
      {:error, reason} ->
        conn |> put_status(404) |> json(%{error: "Workflow not found: #{inspect(reason)}"})
    end
  end

  def delete(conn, %{"id" => id}) do
    path = Path.join("priv/workflows", "#{id}.json")

    case File.rm(path) do
      :ok -> json(conn, %{status: "deleted"})
      {:error, reason} -> conn |> put_status(404) |> json(%{error: inspect(reason)})
    end
  end

  defp serialize_workflow(%Workflow{} = w) do
    %{
      id: w.id,
      name: w.name,
      description: w.description,
      created_at: w.created_at && DateTime.to_iso8601(w.created_at),
      steps: length(w.steps),
      step_details: w.steps,
      metadata: w.metadata
    }
  end

  defp ensure_number(n) when is_number(n), do: n
  defp ensure_number(n) when is_binary(n), do: String.to_integer(n)
  defp ensure_number(_), do: 2
end
