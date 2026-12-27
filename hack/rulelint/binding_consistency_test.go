package main

import (
	"os"
	"path/filepath"
	"runtime"
	"sort"
	"testing"

	"sigs.k8s.io/yaml"
)

type bindingException struct {
	Rule   string `json:"rule"`
	Name   string `json:"name"`
	Reason string `json:"reason"`
}

type exceptionsDoc struct {
	Exceptions []bindingException `json:"exceptions"`
}

type bindingDoc struct {
	Spec struct {
		Rules []struct {
			RuleName string `json:"ruleName"`
		} `json:"rules"`
	} `json:"spec"`
}

func testDir(t *testing.T) string {
	t.Helper()
	_, self, _, ok := runtime.Caller(0)
	if !ok {
		t.Fatal("cannot locate the test file")
	}
	return filepath.Dir(self)
}

func readFileString(t *testing.T, path string) string {
	t.Helper()
	b, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read %s: %v", path, err)
	}
	return string(b)
}

func bindingNames(t *testing.T, path string) []string {
	t.Helper()
	var doc bindingDoc
	if err := yaml.Unmarshal([]byte(stripActions(readFileString(t, path))), &doc); err != nil {
		t.Fatalf("parse binding %s: %v", path, err)
	}
	out := make([]string, 0, len(doc.Spec.Rules))
	for _, r := range doc.Spec.Rules {
		if r.RuleName != "" {
			out = append(out, r.RuleName)
		}
	}
	return out
}

func TestBindingsAndRulesAreConsistent(t *testing.T) {
	dir := testDir(t)
	nodeAgent := filepath.Join(dir, "..", "..", "charts", "bob-daemon", "templates", "node-agent")

	var ex exceptionsDoc
	if err := yaml.Unmarshal([]byte(readFileString(t, filepath.Join(dir, "binding_exceptions.yaml"))), &ex); err != nil {
		t.Fatalf("parse exceptions: %v", err)
	}
	exemptID := map[string]bool{}
	exemptName := map[string]bool{}
	for _, e := range ex.Exceptions {
		if e.Reason == "" {
			t.Errorf("exception rule=%q name=%q has no reason; every exception must carry one", e.Rule, e.Name)
		}
		if e.Rule != "" {
			exemptID[e.Rule] = true
		}
		if e.Name != "" {
			exemptName[e.Name] = true
		}
	}

	parsed, err := parseRules(readFileString(t, filepath.Join(nodeAgent, "default-rules.yaml")))
	if err != nil {
		t.Fatalf("parse default-rules.yaml: %v", err)
	}
	ruleNames := map[string]bool{}
	ruleIDs := map[string]bool{}
	for _, r := range parsed {
		ruleIDs[r.ID] = true
		if r.Name != "" {
			ruleNames[r.Name] = true
		}
	}

	bound := map[string]bool{}
	for _, f := range []string{"default-rule-binding.yaml", "default-rule-binding-namespaced.yaml"} {
		for _, n := range bindingNames(t, filepath.Join(nodeAgent, f)) {
			bound[n] = true
		}
	}

	for id := range exemptID {
		if !ruleIDs[id] {
			t.Errorf("exceptions list names rule id %q, which no rule defines", id)
		}
	}

	var unboundEnabled, danglingBindings []string
	for _, r := range parsed {
		if r.Enabled && r.Name != "" && !bound[r.Name] && !exemptID[r.ID] {
			unboundEnabled = append(unboundEnabled, r.ID+" "+r.Name)
		}
	}
	for n := range bound {
		if !ruleNames[n] && !exemptName[n] {
			danglingBindings = append(danglingBindings, n)
		}
	}
	sort.Strings(unboundEnabled)
	sort.Strings(danglingBindings)
	for _, s := range unboundEnabled {
		t.Errorf("enabled rule %s is named by no binding and is not on the exceptions list", s)
	}
	for _, n := range danglingBindings {
		t.Errorf("binding names %q but no rule defines it; remove the entry or add it to the exceptions list with a reason", n)
	}
}
