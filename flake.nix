{
  description = "IToncek.space site";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    itoncekpkgs = {
      url = "git+https://codeberg.org/itoncek/nix-repo";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    itoncekpkgs,
  }: let
    supportedSystems = ["x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin"];
    forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    pkgsFor = forAllSystems (system: import nixpkgs {inherit system;});
  in {
    packages = forAllSystems (system: {
      default = pkgsFor.${system}.stdenv.mkDerivation {
        pname = "itoncek-space";
        version = "1.0.0";
        src = ./.;

        installPhase = ''
          mkdir -p $out
          cp -r site/* $out/
          ln -s ${itoncekpkgs.packages."x86_64-linux".minecraft-ttf}/share/fonts/truetype $out/static/fonts
        '';
      };
    });

    nixosModules.default = {
      config,
      lib,
      pkgs,
      ...
    }: {
      options.services.itoncek-space = {
        enable = lib.mkEnableOption "Serve";
        domain = lib.mkOption {
          type = lib.types.str;
          example = "itoncek.space";
          description = "Domain name";
        };
      };

      config = lib.mkIf config.services.itoncek-space.enable {
        services.caddy.enable = true;

        services.caddy.virtualHosts.${config.services.itoncek-space.domain} = {
          extraConfig = ''
            respond /.well-known/matrix/client "{\"m.homeserver\":{\"base_url\":\"https://matrix.itoncek.space/\"}}" 200
            respond /.well-known/matrix/server "{\"m.server\":\"matrix.itoncek.space:443\"}" 200
            root * ${self.packages.${pkgs.stdenv.hostPlatform.system}.default}
            file_server
          '';
        };
      };
    };

    apps = forAllSystems (
      system: {
        default = let
          serv = pkgsFor.${system}.writeShellApplication {
            name = "serve";
            runtimeInputs = [pkgsFor.${system}.simple-http-server];
            text = ''
              simple-http-server -i -o  ${self.packages.${system}.default}
            '';
          };
        in {
          type = "app";
          program = "${serv}/bin/serve";
        };
      }
    );
  };
}
