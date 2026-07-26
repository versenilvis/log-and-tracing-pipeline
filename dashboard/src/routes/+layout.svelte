<script lang="ts">
	import { page } from '$app/state'
	import { base } from '$app/paths'
	import '../app.css'

	let { children } = $props()

	const navItems = [
		{ href: `${base}/`, label: 'Overview', icon: '◈' },
		{ href: `${base}/logs`, label: 'Logs', icon: '☰' },
	]

	function isActive(href: string): boolean {
		const path = page.url?.pathname ?? ''
		if (href === `${base}/`) return path === `${base}/` || path === `${base}`
		return path.startsWith(href)
	}
</script>

<svelte:head>
	<title>Log Pipeline</title>
	<meta name="description" content="Log Pipeline observability dashboard" />
</svelte:head>

<div class="shell">
	<nav class="sidebar">
		<div class="sidebar-brand">
			<span class="brand-icon">⬡</span>
			<span class="brand-text">Log Pipeline</span>
		</div>

		<div class="sidebar-nav">
			{#each navItems as item}
				<a
					href={item.href}
					class="nav-item"
					class:active={isActive(item.href)}
				>
					<span class="nav-icon">{item.icon}</span>
					<span class="nav-label">{item.label}</span>
				</a>
			{/each}
		</div>

		<div class="sidebar-footer">
			<div class="version">v0.1.0</div>
		</div>
	</nav>

	<main class="content">
		{@render children()}
	</main>
</div>

<style>
	.shell {
		display: flex;
		height: 100vh;
		overflow: hidden;
	}

	.sidebar {
		width: 200px;
		min-width: 200px;
		background: var(--bg-secondary);
		border-right: 1px solid var(--border);
		display: flex;
		flex-direction: column;
		padding: 0;
	}

	.sidebar-brand {
		display: flex;
		align-items: center;
		gap: 10px;
		padding: 20px 16px;
		border-bottom: 1px solid var(--border);
	}

	.brand-icon {
		font-size: 20px;
		color: var(--accent);
	}

	.brand-text {
		font-weight: 600;
		font-size: 15px;
		letter-spacing: -0.3px;
	}

	.sidebar-nav {
		flex: 1;
		padding: 12px 8px;
		display: flex;
		flex-direction: column;
		gap: 2px;
	}

	.nav-item {
		display: flex;
		align-items: center;
		gap: 10px;
		padding: 10px 12px;
		border-radius: var(--radius);
		color: var(--text-secondary);
		text-decoration: none;
		transition: all 0.15s ease;
		font-size: 13px;
		font-weight: 500;
	}

	.nav-item:hover {
		background: var(--bg-hover);
		color: var(--text-primary);
		text-decoration: none;
	}

	.nav-item.active {
		background: var(--accent);
		color: white;
	}

	.nav-icon {
		font-size: 16px;
		width: 20px;
		text-align: center;
	}

	.sidebar-footer {
		padding: 16px;
		border-top: 1px solid var(--border);
	}

	.version {
		font-size: 11px;
		color: var(--text-muted);
	}

	.content {
		flex: 1;
		overflow-y: auto;
		padding: 24px;
	}
</style>
