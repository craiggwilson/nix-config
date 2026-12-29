{
  config.substrate.modules.ai.clients.skills.write-like-craig = {
    tags = [ "profile:ai" ];

    homeManager = {
      hdwlinux.ai.clients.skills.write-like-craig = ./skill;
    };
  };
}
