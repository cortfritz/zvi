defmodule Zvi.Registry.Watcher do
  @moduledoc """
  Watches the agent registry directory for file changes and broadcasts updates via PubSub.
  """
  use GenServer

  require Logger

  @registry_dir Path.expand("~/.claude/agent-registry")
  @debounce_ms 500

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  def subscribe do
    Phoenix.PubSub.subscribe(Zvi.PubSub, "agent_registry")
  end

  @impl true
  def init(_) do
    File.mkdir_p!(@registry_dir)

    {:ok, pid} =
      FileSystem.start_link(
        dirs: [@registry_dir],
        latency: 1,
        watch_root: true
      )

    FileSystem.subscribe(pid)
    {:ok, %{fs_pid: pid, timer: nil}}
  end

  @impl true
  def handle_info({:file_event, _pid, {path, _events}}, state) do
    if state.timer, do: Process.cancel_timer(state.timer)
    timer = Process.send_after(self(), {:broadcast, path}, @debounce_ms)
    {:noreply, %{state | timer: timer}}
  end

  def handle_info({:file_event, _pid, :stop}, state) do
    Logger.warning("FileSystem watcher stopped")
    {:noreply, state}
  end

  def handle_info({:broadcast, path}, state) do
    session_id = extract_session_id(path)

    Phoenix.PubSub.broadcast(
      Zvi.PubSub,
      "agent_registry",
      {:registry_updated, session_id}
    )

    {:noreply, %{state | timer: nil}}
  end

  defp extract_session_id(path) do
    path
    |> String.replace_prefix(@registry_dir <> "/", "")
    |> String.split("/")
    |> List.first()
  end
end
