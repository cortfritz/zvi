defmodule ZviWeb.PageController do
  use ZviWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
