import { View, div, svg } from "gpui-kit";
import { h_flex } from "gpui-base";
import { spaces, run, openOverlay, theme, window } from "herdr";

export default class WorkspaceTabs extends View {
  render() {
    const t = theme();
    const space = spaces().find(item => item.active);
    const buttons = (space?.tabs ?? []).map(tab => h_flex().id(`workspace-tab-${tab.id}`).h(29).px(10).gap(7)
      .flex_none().items_center().rounded(7).border(1).border_color(tab.active ? t.border : t.chrome)
      .bg(tab.active ? t.raised : t.chrome).text_color(tab.active ? t.foreground : t.muted)
      .hover(el => el.bg(t.hover)).on_click(() => run("tab.select", { id: tab.id }))
      .on_mouse_down("right", (_e, cx) => { cx.stop_propagation(); openOverlay({ mod: "menu", kind: "popup", width: 200,
        props: { tab: "tab", target: { id: tab.id, space: space.id } } }); })
      .child(div().max_w(170).truncate().text_size(12).child(tab.name))
      .when(tab.active, el => el.child(div().id(`workspace-tab-close-${tab.id}`).text_color(t.dim)
        .on_click((_e, cx) => { cx.stop_propagation(); run("tab.close", { id: tab.id }); })
        .child(svg("mods/pane/close.svg").size(12)))));
    const w = window();
    const windowButton = (id, label, action) => div().id(id).size(28).flex_none().flex().items_center().justify_center()
      .rounded(6).text_color(t.dim).hover(el => el.bg(t.hover).text_color(t.foreground)).on_click(action).child(label);
    return h_flex().size_full().min_w(0).px(10).gap(4).items_center().bg(t.chrome).border_b(1).border_color(t.border)
      .child(h_flex().id("workspace-tabs-list").flex_1().flex_shrink_1().min_w(0).h_full().items_center().gap(4).overflow_x_scrollbar().children(buttons))
      .child(windowButton("workspace-tab-new", "+", () => openOverlay({ mod: "new-menu", kind: "popup", width: 250, height: 512 })))
      .child(windowButton("workspace-console-toggle", svg("mods/workspace-chrome/panel-right.svg").size(15), () => run("layout.toggle", { id: "workspace-console" }))
        .tooltip("Show or hide Team and Asks"))
      .when(w?.buttons, el => el.child(windowButton("workspace-minimize", "−", () => run("window.minimize")))
        .child(windowButton("workspace-maximize", w.platform === "windows" ? (w.maximized ? "▣" : "□") : "□", () => run("window.maximize")))
        .child(windowButton("workspace-close", "×", () => run("window.close"))));
  }
}
