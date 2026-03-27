defmodule VisionAgent.WorkflowTest do
  use ExUnit.Case, async: true

  alias VisionAgent.Workflow

  @test_dir "/tmp/vision_agent_test_workflows"

  setup do
    File.rm_rf!(@test_dir)
    File.mkdir_p!(@test_dir)
    on_exit(fn -> File.rm_rf!(@test_dir) end)
    :ok
  end

  test "creates a new workflow" do
    workflow = Workflow.new("test workflow", "A test description")
    assert workflow.name == "test workflow"
    assert workflow.description == "A test description"
    assert workflow.steps == []
    assert workflow.id != nil
  end

  test "adds steps to workflow" do
    workflow =
      Workflow.new("test", "desc")
      |> Workflow.add_step(%{
        description: "Click on desktop",
        action: %{type: :click, coordinates: %{x: 100, y: 200}},
        precondition: "Desktop visible",
        postcondition: "Menu appeared",
        wait_ms: 1000,
        confidence: 0.9
      })
      |> Workflow.add_step(%{
        description: "Type folder name",
        action: %{type: :type, text: "My Folder"},
        precondition: "New folder dialog open",
        postcondition: "Text entered",
        wait_ms: 500,
        confidence: 0.95
      })

    assert length(workflow.steps) == 2
    assert Enum.at(workflow.steps, 0).order == 1
    assert Enum.at(workflow.steps, 1).order == 2
  end

  test "saves and loads workflow" do
    workflow =
      Workflow.new("save test", "testing save/load")
      |> Workflow.add_step(%{
        description: "Test step",
        action: %{type: :click, coordinates: %{x: 50, y: 50}},
        precondition: "ready",
        postcondition: "done",
        wait_ms: 1000,
        confidence: 0.85
      })

    assert {:ok, path} = Workflow.save(workflow, @test_dir)
    assert File.exists?(path)

    assert {:ok, loaded} = Workflow.load(workflow.id, @test_dir)
    assert loaded.name == "save test"
    assert length(loaded.steps) == 1
  end

  test "lists workflows" do
    w1 = Workflow.new("workflow 1", "first")
    w2 = Workflow.new("workflow 2", "second")

    Workflow.save(w1, @test_dir)
    Workflow.save(w2, @test_dir)

    list = Workflow.list(@test_dir)
    assert length(list) == 2
    names = Enum.map(list, & &1.name) |> Enum.sort()
    assert names == ["workflow 1", "workflow 2"]
  end
end
