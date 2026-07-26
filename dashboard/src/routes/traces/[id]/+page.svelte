<script lang="ts">
	import { onMount } from 'svelte'
	import { page } from '$app/state'
	import { goto } from '$app/navigation'
	import { base } from '$app/paths'
	import { getTrace, type Entry } from '$lib/api'

	let entries: Entry[] = $state([])
	let spans: Entry[] = $state([])
	let logs: Entry[] = $state([])
	let loading = $state(true)
	let traceId = $derived(page.params.id ?? '')

	onMount(async () => {
		try {
			const res = await getTrace(traceId)
			entries = res.entries ?? []
			spans = entries.filter(e => e.type === 'span')
			logs = entries.filter(e => e.type === 'log')
		} catch (e) {
			console.error('failed to load trace', e)
		} finally {
			loading = false
		}
	})

	interface SpanNode {
		entry: Entry
		children: SpanNode[]
		depth: number
	}

	function buildTree(): SpanNode[] {
		const map = new Map<string, SpanNode>()
		const roots: SpanNode[] = []

		for (const span of spans) {
			map.set(span.span_id, { entry: span, children: [], depth: 0 })
		}

		for (const span of spans) {
			const node = map.get(span.span_id)!
			if (span.parent_span_id && map.has(span.parent_span_id)) {
				const parent = map.get(span.parent_span_id)!
				parent.children.push(node)
			} else {
				roots.push(node)
			}
		}

		function setDepth(node: SpanNode, depth: number) {
			node.depth = depth
			for (const child of node.children) {
				setDepth(child, depth + 1)
			}
		}
		roots.forEach(r => setDepth(r, 0))

		return roots
	}

	function flattenTree(nodes: SpanNode[]): SpanNode[] {
		const result: SpanNode[] = []
		function walk(n: SpanNode) {
			result.push(n)
			for (const child of n.children) walk(child)
		}
		nodes.forEach(walk)
		return result
	}

	let tree = $derived(buildTree())
	let flatSpans = $derived(flattenTree(tree))

	let maxDuration = $derived(Math.max(...spans.map(s => s.duration_ms || 0), 1))

	function spanHasErrorLog(spanId: string): boolean {
		return logs.some(l =>
			l.span_id === spanId && (l.level === 'error' || l.level === 'warn')
		)
	}

	function barWidth(durationMs: number): string {
		return `${Math.max((durationMs / maxDuration) * 100, 2)}%`
	}

	function formatTime(ts: string): string {
		const d = new Date(ts)
		return d.toLocaleString('en-US', {
			hour: '2-digit', minute: '2-digit', second: '2-digit',
			fractionalSecondDigits: 3, hour12: false
		})
	}

	function levelClass(level: string): string {
		if (level === 'error') return 'level-error'
		if (level === 'warn') return 'level-warn'
		return 'level-info'
	}
</script>

<div class="trace-page">
	<div class="page-header">
		<button class="back-btn" onclick={() => goto(`${base}/logs`)}>← Back to logs</button>
		<h1 class="page-title">Trace <span class="trace-id mono">{traceId.slice(0, 8)}...</span></h1>
	</div>

	{#if loading}
		<div class="loading">loading...</div>
	{:else}
		<div class="waterfall-section">
			<h2 class="section-title">Waterfall ({spans.length} spans)</h2>
			<div class="waterfall">
				{#if flatSpans.length === 0}
					<div class="empty">No spans in this trace</div>
				{/if}

				{#each flatSpans as node}
					{@const span = node.entry}
					<div class="waterfall-row" style="padding-left: {node.depth * 24 + 12}px">
						<div class="span-info">
							<span class="span-service">{span.service}</span>
							<span class="span-name">{span.span_name}</span>
							{#if spanHasErrorLog(span.span_id)}
								<span class="warn-icon" title="Has error/warn logs">⚠</span>
							{/if}
						</div>
						<div class="span-bar-container">
							<div
								class="span-bar"
								class:error={span.status === 'error'}
								class:ok={span.status !== 'error'}
								style="width: {barWidth(span.duration_ms || 0)}"
							>
								<span class="span-duration">{span.duration_ms}ms</span>
							</div>
						</div>
					</div>
				{/each}
			</div>
		</div>

		<div class="logs-section">
			<h2 class="section-title">Logs ({logs.length})</h2>
			<div class="log-list">
				{#if logs.length === 0}
					<div class="empty">No logs in this trace</div>
				{/if}

				{#each logs as log}
					<div class="log-row">
						<span class="log-time mono">{formatTime(log.created_at)}</span>
						<span class="log-service mono">{log.service}</span>
						<span class="level-badge {levelClass(log.level)}">{log.level}</span>
						<span class="log-message">{log.message}</span>
					</div>
				{/each}
			</div>
		</div>
	{/if}
</div>

<style>
	.trace-page {
		max-width: 1400px;
	}

	.page-header {
		margin-bottom: 24px;
	}

	.back-btn {
		display: inline-block;
		margin-bottom: 12px;
		padding: 6px 12px;
		background: var(--bg-card);
		border: 1px solid var(--border);
		border-radius: var(--radius);
		color: var(--text-secondary);
		font-size: 13px;
		transition: all 0.15s;
	}

	.back-btn:hover {
		color: var(--text-primary);
		border-color: var(--accent);
	}

	.page-title {
		font-size: 22px;
		font-weight: 600;
		letter-spacing: -0.5px;
	}

	.trace-id {
		color: var(--accent-light);
		font-size: 18px;
	}

	.mono {
		font-family: 'JetBrains Mono', monospace;
	}

	.section-title {
		font-size: 15px;
		font-weight: 600;
		margin-bottom: 12px;
		color: var(--text-secondary);
	}

	.waterfall-section {
		margin-bottom: 32px;
	}

	.waterfall {
		background: var(--bg-card);
		border: 1px solid var(--border);
		border-radius: var(--radius-lg);
		overflow: hidden;
	}

	.waterfall-row {
		display: flex;
		align-items: center;
		padding: 8px 16px;
		border-bottom: 1px solid var(--border);
		gap: 16px;
		transition: background 0.1s;
	}

	.waterfall-row:last-child {
		border-bottom: none;
	}

	.waterfall-row:hover {
		background: var(--bg-hover);
	}

	.span-info {
		min-width: 280px;
		display: flex;
		align-items: center;
		gap: 8px;
		font-size: 13px;
	}

	.span-service {
		font-family: 'JetBrains Mono', monospace;
		font-size: 12px;
		font-weight: 600;
		color: var(--accent-light);
	}

	.span-name {
		color: var(--text-secondary);
		font-family: 'JetBrains Mono', monospace;
		font-size: 12px;
	}

	.warn-icon {
		font-size: 14px;
		color: var(--yellow);
	}

	.span-bar-container {
		flex: 1;
		height: 24px;
		position: relative;
	}

	.span-bar {
		height: 100%;
		border-radius: var(--radius-sm);
		display: flex;
		align-items: center;
		padding: 0 8px;
		min-width: 40px;
		transition: width 0.3s ease;
	}

	.span-bar.ok {
		background: linear-gradient(90deg, rgba(0, 230, 118, 0.3), rgba(0, 230, 118, 0.15));
		border: 1px solid var(--green-border);
	}

	.span-bar.error {
		background: linear-gradient(90deg, rgba(255, 82, 82, 0.3), rgba(255, 82, 82, 0.15));
		border: 1px solid var(--red-border);
	}

	.span-duration {
		font-family: 'JetBrains Mono', monospace;
		font-size: 11px;
		font-weight: 600;
		white-space: nowrap;
	}

	.span-bar.ok .span-duration {
		color: var(--green);
	}

	.span-bar.error .span-duration {
		color: var(--red);
	}

	.logs-section {
		margin-bottom: 32px;
	}

	.log-list {
		background: var(--bg-card);
		border: 1px solid var(--border);
		border-radius: var(--radius-lg);
		overflow: hidden;
	}

	.log-row {
		display: flex;
		align-items: center;
		gap: 12px;
		padding: 10px 16px;
		border-bottom: 1px solid var(--border);
		font-size: 13px;
		transition: background 0.1s;
	}

	.log-row:last-child {
		border-bottom: none;
	}

	.log-row:hover {
		background: var(--bg-hover);
	}

	.log-time {
		font-size: 12px;
		color: var(--text-muted);
		min-width: 100px;
	}

	.log-service {
		font-size: 12px;
		color: var(--accent-light);
		min-width: 120px;
	}

	.level-badge {
		display: inline-block;
		padding: 2px 8px;
		border-radius: var(--radius-sm);
		font-size: 11px;
		font-weight: 600;
		text-transform: uppercase;
		letter-spacing: 0.3px;
		min-width: 50px;
		text-align: center;
	}

	.level-info {
		background: rgba(68, 138, 255, 0.1);
		color: var(--blue);
	}

	.level-warn {
		background: var(--yellow-bg);
		color: var(--yellow);
	}

	.level-error {
		background: var(--red-bg);
		color: var(--red);
	}

	.log-message {
		flex: 1;
		color: var(--text-secondary);
		overflow: hidden;
		text-overflow: ellipsis;
		white-space: nowrap;
	}

	.loading, .empty {
		color: var(--text-muted);
		padding: 40px;
		text-align: center;
	}
</style>
