defmodule ZviWeb.ErrorJSONTest do
  use ZviWeb.ConnCase, async: true

  test "renders 404" do
    assert ZviWeb.ErrorJSON.render("404.json", %{}) == %{errors: %{detail: "Not Found"}}
  end

  test "renders 500" do
    assert ZviWeb.ErrorJSON.render("500.json", %{}) ==
             %{errors: %{detail: "Internal Server Error"}}
  end
end
