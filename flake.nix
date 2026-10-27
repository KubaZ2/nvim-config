{
  description = "Neovim configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agent-mcp = {
      url = "github:KubaZ2/agent-mcp/feature/flake-package";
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
    modelcontextprotocol-servers = {
      url = "github:modelcontextprotocol/servers";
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
          };

          nixvimLib = nixvim.lib.${system};
          nixvim' = nixvim.legacyPackages.${system};
          nixvimModule = {
            inherit pkgs;
            module = import ./config.nix;
            extraSpecialArgs = {
              inherit (inputs) agent-mcp agentic-filesystem-mcp duckduckgo-mcp-server modelcontextprotocol-servers;
            };
          };
          nvim = nixvim'.makeNixvimWithModule nixvimModule;
        in
        {
          checks = {
            default = nixvimLib.check.mkTestDerivationFromNixvimModule nixvimModule;
          };

          packages = {
            default = nvim;
          };
        };
    };
}
