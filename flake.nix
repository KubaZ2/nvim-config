{
  description = "Neovim configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-parts.url = "github:hercules-ci/flake-parts";
    agent-mcp = {
      url = "github:KubaZ2/agent-mcp";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agentic-filesystem-mcp = {
      url = "github:KubaZ2/agentic-filesystem-mcp";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    duckduckgo-mcp-server = {
      url = "github:nickclyde/duckduckgo-mcp-server";
      flake = false;
    };
    neotest-vstest = {
      url = "github:nsidorenco/neotest-vstest";
      flake = false;
    };
    esp32 = {
      url = "github:Aietes/esp32.nvim";
      flake = false;
    };
    roslyn-nvim = {
      url = "github:seblyng/roslyn.nvim";
      flake = false;
    };
    kotlin-lsp-pr = {
      url = "github:NixOS/nixpkgs/pull/587729/head";
      flake = false;
    };
  };

  outputs =
    { nixvim, flake-parts, ... }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      perSystem =
        { system, ... }:
        let
          pkgs = import inputs.nixpkgs {
            inherit system;
            config.allowUnfree = true;
            overlays = [
              (final: prev: {
                kotlin-lsp = final.callPackage "${inputs.kotlin-lsp-pr}/pkgs/by-name/ko/kotlin-lsp/package.nix" {};
              })
            ];
          };

          nixvimLib = nixvim.lib.${system};
          nixvim' = nixvim.legacyPackages.${system};
          nixvimModule = {
            inherit pkgs;
            module = import ./config.nix;
            extraSpecialArgs = {
              inherit (inputs)
                agent-mcp
                agentic-filesystem-mcp
                duckduckgo-mcp-server
                neotest-vstest
                esp32
                roslyn-nvim;
            };
          };
          nvim = nixvim'.makeNixvimWithModule nixvimModule;
        in
        {
          checks.default = nixvimLib.check.mkTestDerivationFromNixvimModule nixvimModule;

          packages.default = nvim;
        };
    };
}
