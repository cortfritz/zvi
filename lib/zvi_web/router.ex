defmodule ZviWeb.Router do
  use ZviWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {ZviWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", ZviWeb do
    pipe_through :browser

    live "/", DashboardLive, :index
    live "/sessions/:id", SessionLive, :show
  end

  scope "/api", ZviWeb do
    pipe_through :api

    post "/sessions/:id/message", MessageController, :create
  end

  # Other scopes may use custom stacks.
  # scope "/api", ZviWeb do
  #   pipe_through :api
  # end
end
