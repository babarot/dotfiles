-- Closes the tab that holds the pane it runs in.
for _, w in ipairs(rex.session.view{}.windows) do
  for _, layer in ipairs(w.layers) do
    for _, b in ipairs(layer.blocks) do
      if b.block_id == rex.args.pane then
        return rex.session.close_window{ window_id = w.window_id }
      end
    end
  end
end
