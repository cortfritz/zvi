defmodule ZviWeb.MessageController do
  use ZviWeb, :controller

  alias Zvi.Registry

  def create(conn, %{"id" => session_id, "message" => message}) do
    Registry.send_message(session_id, message)
    json(conn, %{status: "ok", session_id: session_id})
  end
end
