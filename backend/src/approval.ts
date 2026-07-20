// Approval gate: the agent calls waitForApproval() and blocks until
// approve() or deny() is called from outside (Milestone 3: ✕/○ buttons).

let pendingResolve: ((approved: boolean) => void) | null = null;

export function hasPendingApproval(): boolean {
  return pendingResolve !== null;
}

export function waitForApproval(): Promise<boolean> {
  return new Promise((resolve) => {
    pendingResolve = resolve;
  });
}

// --- Stubs wired to ✕ (approve) and ○ (deny) in Milestone 3 ---

export function approve(): void {
  console.log("[approval] approve");
  pendingResolve?.(true);
  pendingResolve = null;
}

export function deny(): void {
  console.log("[approval] deny");
  pendingResolve?.(false);
  pendingResolve = null;
}
