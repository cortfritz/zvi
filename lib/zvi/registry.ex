defmodule Zvi.Registry do
  @moduledoc """
  Reads and parses agent session data from the registry directory.
  """

  @registry_dir Path.expand("~/.claude/agent-registry")

  def registry_dir, do: @registry_dir

  def list_sessions do
    case File.ls(@registry_dir) do
      {:ok, entries} ->
        entries
        |> Enum.filter(&File.dir?(Path.join(@registry_dir, &1)))
        |> Enum.map(&load_session/1)
        |> Enum.reject(&is_nil/1)
        |> Enum.sort_by(&(&1.updated_at || ~U[1970-01-01 00:00:00Z]), {:desc, DateTime})

      {:error, _} ->
        []
    end
  end

  def load_session(session_id) do
    dir = Path.join(@registry_dir, session_id)

    case read_frontmatter(Path.join(dir, "session.md")) do
      {:ok, meta, body} ->
        mission = read_frontmatter(Path.join(dir, "mission.md"))
        todos = read_frontmatter(Path.join(dir, "todos.md"))
        current = read_frontmatter(Path.join(dir, "current.md"))
        activity = read_plain(Path.join(dir, "activity.md"))
        docs = list_docs(Path.join(dir, "docs"))
        inbox = list_inbox(Path.join(dir, "inbox"))

        %{
          id: session_id,
          short_id: String.slice(session_id, 0, 8),
          status: resolve_status(meta, activity),
          cwd: meta["cwd"],
          project: extract_project(meta, mission),
          started_at: parse_datetime(meta["started_at"]),
          updated_at: parse_datetime(meta["updated_at"]),
          session_body: body,
          mission: format_frontmatter_result(mission),
          todos: format_todos(todos),
          current: format_frontmatter_result(current),
          activity: activity,
          docs: docs,
          inbox_count: length(inbox)
        }

      {:error, _} ->
        nil
    end
  end

  def send_message(session_id, message) do
    inbox_dir = Path.join([@registry_dir, session_id, "inbox"])
    File.mkdir_p!(inbox_dir)

    timestamp =
      DateTime.utc_now()
      |> DateTime.to_iso8601()
      |> String.replace(":", "-")

    path = Path.join(inbox_dir, "#{timestamp}.md")
    File.write!(path, message)
    :ok
  end

  def resume_session(session_id, message) do
    System.cmd("claude", ["--resume", session_id, "-p", message],
      stderr_to_stdout: true,
      env: []
    )
  end

  defp read_frontmatter(path) do
    case File.read(path) do
      {:ok, content} ->
        case String.split(content, ~r/\n---\n/, parts: 3) do
          ["---" <> _, yaml, body] ->
            case YamlElixir.read_from_string(yaml) do
              {:ok, meta} -> {:ok, meta, String.trim(body)}
              _ -> {:ok, %{}, String.trim(content)}
            end

          _ ->
            {:ok, %{}, String.trim(content)}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp read_plain(path) do
    case File.read(path) do
      {:ok, content} -> String.trim(content)
      {:error, _} -> nil
    end
  end

  defp list_docs(dir) do
    case File.ls(dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.map(fn file ->
          path = Path.join(dir, file)
          %{name: file, content: read_plain(path)}
        end)

      {:error, _} ->
        []
    end
  end

  defp list_inbox(dir) do
    case File.ls(dir) do
      {:ok, files} -> Enum.filter(files, &String.ends_with?(&1, ".md"))
      {:error, _} -> []
    end
  end

  defp resolve_status(meta, _activity) do
    raw_status = meta["status"] || "unknown"
    updated_at = parse_datetime(meta["updated_at"])

    cond do
      raw_status == "active" and fresh?(updated_at, 120) -> :active
      raw_status == "active" -> :stale
      raw_status == "idle" and fresh?(updated_at, 1800) -> :idle
      raw_status == "idle" -> :stale
      true -> :unknown
    end
  end

  defp fresh?(nil, _seconds), do: false

  defp fresh?(%DateTime{} = dt, seconds) do
    DateTime.diff(DateTime.utc_now(), dt) < seconds
  end

  defp parse_datetime(nil), do: nil
  defp parse_datetime(""), do: nil

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  defp parse_datetime(_), do: nil

  defp extract_project(meta, {:ok, mission_meta, _body}) do
    mission_meta["project"] || extract_project_from_cwd(meta["cwd"])
  end

  defp extract_project(meta, _), do: extract_project_from_cwd(meta["cwd"])

  defp extract_project_from_cwd(nil), do: "unknown"
  defp extract_project_from_cwd(cwd), do: Path.basename(cwd)

  defp format_frontmatter_result({:ok, meta, body}), do: %{meta: meta, body: body}
  defp format_frontmatter_result(_), do: nil

  defp format_todos({:ok, _meta, body}) do
    body
    |> String.split("\n")
    |> Enum.filter(&String.match?(&1, ~r/^- \[[ x]\]/))
    |> Enum.map(fn line ->
      done = String.contains?(line, "[x]")
      text = String.replace(line, ~r/^- \[[ x]\]\s*/, "")
      %{done: done, text: text}
    end)
  end

  defp format_todos(_), do: []
end
