"use strict";
const SUPPORTED_SCHEMA = "funes-evidence-cases/1";
function requireElement(selector) {
    const element = document.querySelector(selector);
    if (!element) {
        throw new Error(`Minimal evidence UI markup is incomplete: ${selector}`);
    }
    return element;
}
const caseSelect = requireElement("#case-select");
const caseTitle = requireElement("#case-title");
const caseSummary = requireElement("#case-summary");
const caseStatus = requireElement("#case-status");
const caseCommand = requireElement("#case-command");
const commandLabel = requireElement("#command-label");
const caseObserved = requireElement("#case-observed");
const caseVerifier = requireElement("#case-verifier");
const caseProves = requireElement("#case-proves");
const caseDoesNotProve = requireElement("#case-does-not-prove");
const provenanceNote = requireElement("#provenance-note");
const limitationsNote = requireElement("#limitations-note");
const loadError = requireElement("#load-error");
function renderObserved(facts) {
    caseObserved.replaceChildren(...facts.flatMap((fact) => {
        const term = document.createElement("dt");
        term.textContent = fact.label;
        const value = document.createElement("dd");
        value.textContent = fact.value;
        return [term, value];
    }));
}
function renderVerifier(run) {
    if (run === null) {
        const note = document.createElement("p");
        note.className = "verifier-absent";
        note.textContent =
            "No verifier run: no bundle exists for this case yet. Nothing is shown in place of one.";
        caseVerifier.replaceChildren(note);
        return;
    }
    const command = document.createElement("code");
    command.textContent = run.command;
    const exit = document.createElement("p");
    exit.className = "verifier-exit";
    exit.textContent = `exit status ${run.exitStatus}`;
    exit.dataset.ok = run.exitStatus === 0 ? "true" : "false";
    const output = document.createElement("pre");
    output.textContent = run.lines.join("\n");
    caseVerifier.replaceChildren(command, exit, output);
}
function visibleTitle(item) {
    return item.id === "C09" && item.state === "NOT_RUN" ? "QNX target execution · not run" : item.title;
}
function renderCase(data, id) {
    const evidenceCase = data.cases.find((candidate) => candidate.id === id) ?? data.cases[0];
    caseTitle.textContent = `${evidenceCase.id} · ${visibleTitle(evidenceCase)}`;
    caseSummary.textContent = evidenceCase.summary;
    caseStatus.textContent = evidenceCase.statusLabel;
    caseStatus.dataset.state = evidenceCase.state;
    commandLabel.textContent =
        evidenceCase.verifier === null ? "Command, not executed" : evidenceCase.state === "OBSERVED_BUILD" ? "Recorded command" : "Observed command";
    caseCommand.textContent = evidenceCase.command;
    caseProves.textContent = evidenceCase.proves;
    caseDoesNotProve.textContent = evidenceCase.doesNotProve;
    renderObserved(evidenceCase.observed);
    renderVerifier(evidenceCase.verifier);
}
function renderProvenance(data) {
    const p = data.provenance;
    provenanceNote.textContent = [
        `generated ${data.generatedAtUtc} by ${data.generatedBy}`,
        `commit ${p.sourceCommit.slice(0, 12)}${p.sourceDirty ? " (dirty tree)" : ""}`,
        p.hostKernel,
        p.compiler,
        `QNX toolchain: ${p.qnxToolchainStatus}`,
    ].join(" · ");
    limitationsNote.textContent = data.verifierLimitations;
}
function failClosed(reason) {
    loadError.hidden = false;
    loadError.textContent = `Evidence not loaded: ${reason}. This page shows no cases rather than placeholder ones. Run "npm run build" and serve dist/.`;
    caseSelect.disabled = true;
    requireElement(".case-panel").hidden = true;
}
async function main() {
    let data;
    try {
        const response = await fetch("cases.json", { cache: "no-store" });
        if (!response.ok) {
            throw new Error(`HTTP ${response.status}`);
        }
        data = (await response.json());
    }
    catch (error) {
        failClosed(error instanceof Error ? error.message : "cases.json unreadable");
        return;
    }
    if (data.schema !== SUPPORTED_SCHEMA) {
        failClosed(`unsupported schema ${String(data.schema)}`);
        return;
    }
    if (!Array.isArray(data.cases) || data.cases.length === 0) {
        failClosed("cases.json contains no cases");
        return;
    }
    for (const evidenceCase of data.cases) {
        const option = document.createElement("option");
        option.value = evidenceCase.id;
        option.textContent = `${evidenceCase.id} · ${visibleTitle(evidenceCase)}`;
        caseSelect.append(option);
    }
    renderProvenance(data);
    caseSelect.value = (data.cases.find(item => item.id === "C05") ?? data.cases[0]).id;
    const inspect = requireElement("#inspect-qnx");
    inspect.hidden = !data.cases.some(item => item.id === "C08");
    inspect.addEventListener("click", () => {
        caseSelect.value = "C08";
        renderCase(data, caseSelect.value);
        caseTitle.focus();
    });
    caseSelect.addEventListener("change", () => renderCase(data, caseSelect.value));
    renderCase(data, caseSelect.value);
}
void main();
