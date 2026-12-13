// Bearing for Windows: the web app in the system WebView2, so it stays a few MB and uses little memory.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]
fn main() {
    tauri::Builder::default().run(tauri::generate_context!()).expect("Bearing failed to start");
}
