/// Where the CLIs live and the PATH their children get (a GUI app does not
/// inherit the login shell PATH).
class CliEnv {
  const CliEnv({this.claude, this.opencode, this.path});
  final String? claude, opencode, path;
}
