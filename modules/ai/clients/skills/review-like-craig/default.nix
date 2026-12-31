{
  config.substrate.modules.ai.clients.skills.review-like-craig = {
    tags = [ "profile:ai" ];

    homeManager = {
      hdwlinux.ai.clients.skills.review-like-craig = ./skill;
    };
  };
}
