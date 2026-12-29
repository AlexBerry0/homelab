set shell := ["bash", "-euo", "pipefail", "-c"]

k8s_version := "1.36.0"
crd_schema := "https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json"

check: check-fmt check-nix check-k8s check-helm check-secrets check-renovate

check-fmt:
    alejandra --check .

check-nix:
    nix eval .#nixosConfigurations.yoga6.config.system.build.toplevel.drvPath
    nix eval .#nixosConfigurations.desktop1.config.system.build.toplevel.drvPath
    nix eval .#nixosConfigurations.desktop2.config.system.build.toplevel.drvPath
    nix eval .#nixosConfigurations.gateway.config.system.build.toplevel.drvPath

check-k8s:
    kubeconform -strict -summary -kubernetes-version {{k8s_version}} -schema-location default -schema-location '{{crd_schema}}' kubernetes/core
    find kubernetes/apps -type d | sort | while read -r dir; do \
      p="$dir"; skip=0; while [ "$p" != "kubernetes/apps" ] && [ "$p" != "." ]; do p="$(dirname "$p")"; if [ -f "$p/kustomization.yaml" ]; then skip=1; fi; done; if [ "$skip" -eq 1 ]; then continue; fi; \
      if [ -f "$dir/kustomization.yaml" ]; then \
        if yq -e '.generators | length > 0' "$dir/kustomization.yaml" >/dev/null 2>&1; then \
          tmp="$(mktemp -d)"; cp -r "$dir"/. "$tmp/"; find "$tmp" -name '*.enc.yaml' -delete; find "$tmp" -name 'secret-generator.yaml' -delete; yq -i 'del(.generators)' "$tmp/kustomization.yaml"; if yq -e '((.resources // []) + (.configMapGenerator // []) + (.secretGenerator // []) + (.components // [])) | length > 0' "$tmp/kustomization.yaml" >/dev/null 2>&1; then kustomize build "$tmp" | kubeconform -strict -summary -kubernetes-version {{k8s_version}} -schema-location default -schema-location '{{crd_schema}}'; fi; rm -rf "$tmp"; \
        else \
          kustomize build "$dir" | kubeconform -strict -summary -kubernetes-version {{k8s_version}} -schema-location default -schema-location '{{crd_schema}}'; \
        fi; \
      elif find "$dir" -maxdepth 1 -type f \( -name '*.yaml' -o -name '*.yml' \) | grep -q .; then \
        find "$dir" -maxdepth 1 -type f \( -name '*.yaml' -o -name '*.yml' \) | sort | xargs kubeconform -strict -summary -kubernetes-version {{k8s_version}} -schema-location default -schema-location '{{crd_schema}}'; \
      fi; \
    done

check-helm:
    find kubernetes/core -type f \( -name '*.yaml' -o -name '*.yml' \) | sort | while read -r f; do \
      chart="$(yq -r '.spec.source.chart // ""' "$f")"; [ -n "$chart" ] || continue; \
      name="$(yq -r '.metadata.name' "$f")"; repo="$(yq -r '.spec.source.repoURL' "$f")"; ver="$(yq -r '.spec.source.targetRevision' "$f")"; ns="$(yq -r '.spec.destination.namespace' "$f")"; \
      vals="$(mktemp)"; yq '.spec.source.helm.valuesObject // {}' "$f" > "$vals"; \
      helm template "$name" "$chart" --repo "$repo" --version "$ver" --namespace "$ns" -f "$vals" | kubeconform -strict -skip CustomResourceDefinition -summary -kubernetes-version {{k8s_version}} -schema-location default -schema-location '{{crd_schema}}'; \
      rm -f "$vals"; \
    done

check-secrets:
    find nix/secrets kubernetes -type f \( -name '*.enc.yaml' -o -name '*.enc.yml' -o -path 'nix/secrets/*.yaml' \) | sort | while read -r f; do \
      status="$(sops filestatus "$f" | yq -p json -r '.encrypted')"; \
      if [ "$status" != "true" ]; then echo "NOT ENCRYPTED: $f"; exit 1; fi; \
    done
    bad="$(find kubernetes -type f \( -name '*.yaml' -o -name '*.yml' \) ! -name '*.enc.yaml' ! -name '*.enc.yml' -print0 | sort -z | xargs -0 yq eval-all -r 'select(tag == "!!map" and .kind == "Secret") | filename' | sort -u || true)"; if [ -n "$bad" ]; then echo "PLAINTEXT SECRET MANIFESTS: $bad"; exit 1; fi
    gitleaks detect --no-banner --redact --source . --config .gitleaks.toml

check-renovate:
    nix shell --inputs-from . nixpkgs#renovate -c renovate-config-validator renovate.json5
