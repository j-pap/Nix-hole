{
  lib,
  pkgs,
  secrets,
  ...
}:
let
  useNixPlugins = true;
in
{
  ###########################
  ##      CUSTOM ARGS      ##
  ###########################
  _module.args = {
    secrets = (
      assert lib.assertMsg useNixPlugins
        "nixSecrets cannot be accessed because nix-plugins is not enabled.";
      assert lib.assertMsg (builtins ? extraBuiltins.readSops)
        "The extraBuiltin 'readSops' could not be read. Verify that 'nix.settings.plugin-files' & 'nix.settings.extra-builtins-file' are defined correctly.";
      builtins.extraBuiltins.readSops ../secrets/secrets.nix
    );

    domain = secrets.domain;

    github = {
      email = "205946337+j-pap@users.noreply.github.com";
      name = "j-pap";
    };

    host = {
      name = "pihole1";
      eth = "end0";
      ip = secrets.host.ip;
      sm = secrets.host.subnet;
      dg = secrets.host.gateway;
      timeZone = "America/Chicago";
    };

    network = {
      cidr = secrets.network.cidr;
      dg = secrets.network.gateway;
    };

    pihole = {
      pwhash = secrets.pihole.pwhash;
      totp = secrets.pihole.totp;
      apphash = secrets.pihole.apphash;
    };

    ssh = {
      knownHosts = {
        "FW13".publicKey =
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGQQSTCKMqWNCTIFsND7Da2EUTjYktXX8xNl7Yf4X4At";
        "T1".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPiwqkVHyuJgJAdln6Wg7NXip2awN38aXddPydQhTw18";
      };
      userKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAMoEb31xABf0fovDku5zBfBDI2sKCixc31wndQj5VhT"
      ];
    };

    user = {
      name = "pi";
      pass = secrets.user.pass;
    };

    vrrp = {
      addr = secrets.vrrp.addr;
      pass = secrets.vrrp.pass;
      backup.ip = secrets.vrrp.backup.ip;
    };

    webServer.ip = secrets.web_server.ip;
  };

  nix.settings = lib.optionalAttrs useNixPlugins {
    extra-builtins-file = [
      (pkgs.writeText "extra-builtins.nix" ''
        { exec, ... }: {
          readSops = secret: exec [ "sops" "-d" secret ];
        }
      '')
    ];
    plugin-files = [ "${pkgs.nix-plugins}/lib/nix/plugins" ];
  };
}
