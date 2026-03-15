defmodule ZviWeb.DashboardLive do
  use ZviWeb, :live_view

  alias Zvi.Registry

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Registry.Watcher.subscribe()
    sessions = Registry.list_sessions()

    {:ok,
     assign(socket,
       page_title: "All Agents",
       sessions: sessions,
       filter: :all
     )}
  end

  @impl true
  def handle_info({:registry_updated, _session_id}, socket) do
    sessions = Registry.list_sessions()
    {:noreply, assign(socket, sessions: sessions)}
  end

  @impl true
  def handle_event("filter", %{"status" => status}, socket) do
    filter = String.to_existing_atom(status)
    {:noreply, assign(socket, filter: filter)}
  end

  defp filtered_sessions(sessions, :all), do: sessions
  defp filtered_sessions(sessions, status), do: Enum.filter(sessions, &(&1.status == status))

  defp status_color(:active), do: "badge-success"
  defp status_color(:idle), do: "badge-warning"
  defp status_color(:stale), do: "badge-ghost"
  defp status_color(_), do: "badge-neutral"

  defp status_dot(:active), do: "bg-success"
  defp status_dot(:idle), do: "bg-warning"
  defp status_dot(:stale), do: "bg-base-300"
  defp status_dot(_), do: "bg-neutral"

  defp time_ago(nil), do: "unknown"

  defp time_ago(%DateTime{} = dt) do
    diff = DateTime.diff(DateTime.utc_now(), dt)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86400)}d ago"
    end
  end

  defp todo_progress([]), do: nil

  defp todo_progress(todos) do
    done = Enum.count(todos, & &1.done)
    total = length(todos)
    {done, total}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="flex items-center justify-between">
        <h1 class="text-2xl font-bold">Zvi -- Agent Tracker</h1>
        <div class="flex gap-2">
          <button
            :for={status <- [:all, :active, :idle, :stale]}
            phx-click="filter"
            phx-value-status={status}
            class={[
              "btn btn-sm",
              @filter == status && "btn-primary",
              @filter != status && "btn-ghost"
            ]}
          >
            {status |> Atom.to_string() |> String.capitalize()}
          </button>
        </div>
      </div>

      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        <.link
          :for={session <- filtered_sessions(@sessions, @filter)}
          navigate={~p"/sessions/#{session.id}"}
          class="card bg-base-200 shadow-sm hover:shadow-md transition-shadow cursor-pointer"
        >
          <div class="card-body p-4 space-y-2">
            <div class="flex items-center justify-between">
              <div class="flex items-center gap-2">
                <div class={["w-2 h-2 rounded-full", status_dot(session.status)]} />
                <span class="font-mono text-sm opacity-70">{session.short_id}</span>
              </div>
              <span class={["badge badge-sm", status_color(session.status)]}>
                {session.status}
              </span>
            </div>

            <h2 class="card-title text-base">
              {session.project}
            </h2>

            <p :if={session.mission} class="text-sm opacity-80 line-clamp-2">
              {session.mission.meta["summary"] || session.mission.body}
            </p>

            <p :if={session.current} class="text-xs opacity-60">
              Now: {session.current.meta["operation"] || "working"}
            </p>

            <div class="flex items-center justify-between text-xs opacity-50">
              <span>{time_ago(session.updated_at)}</span>
              <div :if={todo_progress(session.todos)} class="flex items-center gap-1">
                <progress
                  class="progress progress-primary w-16"
                  value={elem(todo_progress(session.todos), 0)}
                  max={elem(todo_progress(session.todos), 1)}
                />
                <span>
                  {elem(todo_progress(session.todos), 0)}/{elem(todo_progress(session.todos), 1)}
                </span>
              </div>
            </div>

            <div :if={session.inbox_count > 0} class="text-xs text-warning">
              {session.inbox_count} pending message(s)
            </div>
          </div>
        </.link>
      </div>

      <div :if={filtered_sessions(@sessions, @filter) == []} class="text-center py-12 opacity-50">
        <p class="text-lg">No agents found.</p>
        <p class="text-sm mt-2">Start a Claude Code session to see it appear here.</p>
      </div>
    </div>
    """
  end
end
