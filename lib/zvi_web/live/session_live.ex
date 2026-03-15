defmodule ZviWeb.SessionLive do
  use ZviWeb, :live_view

  alias Zvi.Registry

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    if connected?(socket), do: Registry.Watcher.subscribe()

    case Registry.load_session(id) do
      nil ->
        {:ok,
         socket
         |> put_flash(:error, "Session not found")
         |> push_navigate(to: ~p"/")}

      session ->
        {:ok,
         assign(socket,
           page_title: "#{session.project} -- #{session.short_id}",
           session: session,
           message: "",
           tab: :overview
         )}
    end
  end

  @impl true
  def handle_info({:registry_updated, session_id}, socket) do
    if session_id == socket.assigns.session.id do
      case Registry.load_session(session_id) do
        nil -> {:noreply, socket}
        session -> {:noreply, assign(socket, session: session)}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, tab: String.to_existing_atom(tab))}
  end

  def handle_event("update_message", %{"message" => message}, socket) do
    {:noreply, assign(socket, message: message)}
  end

  def handle_event("send_message", %{"message" => message}, socket) do
    session = socket.assigns.session

    if String.trim(message) != "" do
      Registry.send_message(session.id, String.trim(message))

      {:noreply,
       socket
       |> assign(message: "")
       |> put_flash(:info, "Message sent to inbox")}
    else
      {:noreply, socket}
    end
  end

  def handle_event("resume_session", %{"message" => message}, socket) do
    session = socket.assigns.session

    if String.trim(message) != "" do
      Task.start(fn ->
        Registry.resume_session(session.id, String.trim(message))
      end)

      {:noreply,
       socket
       |> assign(message: "")
       |> put_flash(:info, "Session resumed with message")}
    else
      {:noreply, socket}
    end
  end

  defp status_color(:active), do: "badge-success"
  defp status_color(:idle), do: "badge-warning"
  defp status_color(:stale), do: "badge-ghost"
  defp status_color(_), do: "badge-neutral"

  defp format_time(nil), do: "unknown"

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="flex items-center gap-4">
        <.link navigate={~p"/"} class="btn btn-ghost btn-sm">&larr; All Agents</.link>
        <h1 class="text-xl font-bold flex items-center gap-2">
          {session_title(@session)}
          <span class={["badge", status_color(@session.status)]}>{@session.status}</span>
        </h1>
      </div>

      <%!-- Session metadata --%>
      <div class="grid grid-cols-2 md:grid-cols-4 gap-2 text-sm">
        <div class="bg-base-200 rounded p-2">
          <span class="opacity-50 block">Session</span>
          <span class="font-mono text-xs">{@session.short_id}</span>
        </div>
        <div class="bg-base-200 rounded p-2">
          <span class="opacity-50 block">Directory</span>
          <span class="text-xs">{@session.cwd || "unknown"}</span>
        </div>
        <div class="bg-base-200 rounded p-2">
          <span class="opacity-50 block">Started</span>
          <span class="text-xs">{format_time(@session.started_at)}</span>
        </div>
        <div class="bg-base-200 rounded p-2">
          <span class="opacity-50 block">Updated</span>
          <span class="text-xs">{format_time(@session.updated_at)}</span>
        </div>
      </div>

      <%!-- Tabs --%>
      <div role="tablist" class="tabs tabs-bordered">
        <button
          :for={tab <- [:overview, :activity, :docs, :message]}
          role="tab"
          phx-click="switch_tab"
          phx-value-tab={tab}
          class={["tab", @tab == tab && "tab-active"]}
        >
          {tab |> Atom.to_string() |> String.capitalize()}
        </button>
      </div>

      <%!-- Tab content --%>
      <div :if={@tab == :overview} class="space-y-4">
        <.section title="Mission" content={@session.mission} />
        <.section title="Current Operation" content={@session.current} />
        <.todo_list todos={@session.todos} />
      </div>

      <div :if={@tab == :activity}>
        <.activity_log activity={@session.activity} />
      </div>

      <div :if={@tab == :docs}>
        <.docs_list docs={@session.docs} />
      </div>

      <div :if={@tab == :message}>
        <.message_form
          session={@session}
          message={@message}
        />
      </div>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :content, :map, default: nil

  defp section(assigns) do
    ~H"""
    <div class="card bg-base-200">
      <div class="card-body p-4">
        <h3 class="card-title text-sm opacity-60">{@title}</h3>
        <div :if={@content}>
          <p :if={@content.meta["summary"]} class="font-medium">{@content.meta["summary"]}</p>
          <p class="text-sm mt-1 whitespace-pre-wrap">{@content.body}</p>
        </div>
        <p :if={!@content} class="text-sm opacity-40">Not reported</p>
      </div>
    </div>
    """
  end

  attr :todos, :list, required: true

  defp todo_list(assigns) do
    ~H"""
    <div class="card bg-base-200">
      <div class="card-body p-4">
        <h3 class="card-title text-sm opacity-60">Tasks</h3>
        <ul :if={@todos != []} class="space-y-1">
          <li :for={todo <- @todos} class="flex items-center gap-2 text-sm">
            <input type="checkbox" class="checkbox checkbox-sm" checked={todo.done} disabled />
            <span class={todo.done && "line-through opacity-50"}>{todo.text}</span>
          </li>
        </ul>
        <p :if={@todos == []} class="text-sm opacity-40">No tasks reported</p>
      </div>
    </div>
    """
  end

  attr :activity, :string, default: nil

  defp activity_log(assigns) do
    ~H"""
    <div class="card bg-base-200">
      <div class="card-body p-4">
        <h3 class="card-title text-sm opacity-60">Tool Activity</h3>
        <pre :if={@activity} class="text-xs font-mono whitespace-pre-wrap max-h-96 overflow-y-auto">{@activity}</pre>
        <p :if={!@activity} class="text-sm opacity-40">No activity recorded</p>
      </div>
    </div>
    """
  end

  attr :docs, :list, required: true

  defp docs_list(assigns) do
    ~H"""
    <div class="space-y-4">
      <div :for={doc <- @docs} class="card bg-base-200">
        <div class="card-body p-4">
          <h3 class="card-title text-sm">{doc.name}</h3>
          <pre class="text-xs whitespace-pre-wrap max-h-64 overflow-y-auto">{doc.content}</pre>
        </div>
      </div>
      <p :if={@docs == []} class="text-sm opacity-40">No documents attached</p>
    </div>
    """
  end

  attr :session, :map, required: true
  attr :message, :string, required: true

  defp message_form(assigns) do
    ~H"""
    <div class="card bg-base-200">
      <div class="card-body p-4 space-y-4">
        <h3 class="card-title text-sm opacity-60">Send Message to Agent</h3>

        <textarea
          class="textarea textarea-bordered w-full"
          rows="4"
          placeholder="Type a message to this agent..."
          phx-keyup="update_message"
          phx-key=""
          value={@message}
          name="message"
        >{@message}</textarea>

        <div class="flex gap-2">
          <button
            class="btn btn-primary btn-sm"
            phx-click="send_message"
            phx-value-message={@message}
          >
            Drop in Inbox
          </button>
          <button
            :if={@session.status in [:idle, :stale]}
            class="btn btn-secondary btn-sm"
            phx-click="resume_session"
            phx-value-message={@message}
          >
            Resume Session
          </button>
        </div>

        <p class="text-xs opacity-50">
          "Drop in Inbox" writes a file the agent checks on next prompt.
          "Resume Session" uses <code>claude --resume</code> to continue an idle session.
        </p>
      </div>
    </div>
    """
  end

  defp session_title(session) do
    if session.mission && session.mission.meta["summary"] do
      "#{session.project}: #{session.mission.meta["summary"]}"
    else
      session.project
    end
  end
end
