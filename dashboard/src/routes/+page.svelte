<script lang="ts">
	import { onMount, tick } from 'svelte'
	import { getStats, type StatsResponse } from '$lib/api'
	import Chart from 'chart.js/auto'

	let stats: StatsResponse | null = $state(null)
	let loading = $state(true)
	let chartCanvas: HTMLCanvasElement | undefined = $state(undefined)
	let chart: Chart | null = $state(null)

	onMount(async () => {
		try {
			stats = await getStats()
		} catch (e) {
			console.error('failed to load stats', e)
		} finally {
			loading = false
		}
		
		await tick()
		await renderChart()
	})

	async function renderChart() {
		if (!stats?.timeline?.length || !chartCanvas) return

		const labels = stats.timeline.map(p => {
			const d = new Date(p.hour)
			return d.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit', hour12: false })
		})
		const data = stats.timeline.map(p => p.count)

		if (chart) chart.destroy()

		chart = new Chart(chartCanvas, {
			type: 'line',
			data: {
				labels,
				datasets: [{
					label: 'Entries / hour',
					data,
					borderColor: '#6c5ce7',
					backgroundColor: 'rgba(108, 92, 231, 0.1)',
					fill: true,
					tension: 0.4,
					pointRadius: 3,
					pointBackgroundColor: '#6c5ce7',
					borderWidth: 2
				}]
			},
			options: {
				responsive: true,
				maintainAspectRatio: false,
				plugins: {
					legend: { display: false }
				},
				scales: {
					x: {
						grid: { color: 'rgba(42, 42, 62, 0.5)' },
						ticks: { color: '#9898b0', font: { size: 11 } }
					},
					y: {
						grid: { color: 'rgba(42, 42, 62, 0.5)' },
						ticks: { color: '#9898b0', font: { size: 11 } },
						beginAtZero: true
					}
				}
			}
		})
	}

	function errorRate(): string {
		if (!stats?.summary) return '0'
		const { total_errors, total_entries } = stats.summary
		if (total_entries === 0) return '0'
		return ((total_errors / total_entries) * 100).toFixed(1)
	}
</script>

<div class="overview">
	<h1 class="page-title">Overview</h1>

	{#if loading}
		<div class="loading">loading...</div>
	{:else if stats}
		<div class="stats-grid">
			<div class="stat-card">
				<div class="stat-label">Logs today</div>
				<div class="stat-value">{stats.summary.total_logs.toLocaleString()}</div>
			</div>
			<div class="stat-card">
				<div class="stat-label">Traces today</div>
				<div class="stat-value">{stats.summary.total_traces.toLocaleString()}</div>
			</div>
			<div class="stat-card">
				<div class="stat-label">Errors today</div>
				<div class="stat-value error">{stats.summary.total_errors.toLocaleString()}</div>
			</div>
			<div class="stat-card">
				<div class="stat-label">Error rate</div>
				<div class="stat-value" class:error={Number(errorRate()) > 5}>{errorRate()}%</div>
			</div>
		</div>

		<div class="chart-section">
			<h2 class="section-title">Entry volume (last 24h)</h2>
			<div class="chart-container">
				{#if stats.timeline?.length}
					<canvas bind:this={chartCanvas}></canvas>
				{:else}
					<div class="empty">No data in the last 24 hours</div>
				{/if}
			</div>
		</div>

		<div class="errors-section">
			<h2 class="section-title">Top error services</h2>
			{#if stats.top_errors?.length}
				<div class="error-table">
					<div class="error-header">
						<span>Service</span>
						<span>Errors</span>
					</div>
					{#each stats.top_errors as svc}
						<div class="error-row">
							<span class="service-name">{svc.service}</span>
							<span class="error-count">{svc.error_count}</span>
						</div>
					{/each}
				</div>
			{:else}
				<div class="empty">No errors found</div>
			{/if}
		</div>
	{:else}
		<div class="empty">Failed to load stats</div>
	{/if}
</div>

<style>
	.overview {
		max-width: 1100px;
	}

	.page-title {
		font-size: 22px;
		font-weight: 600;
		margin-bottom: 24px;
		letter-spacing: -0.5px;
	}

	.loading {
		color: var(--text-secondary);
		padding: 40px 0;
	}

	.stats-grid {
		display: grid;
		grid-template-columns: repeat(4, 1fr);
		gap: 16px;
		margin-bottom: 32px;
	}

	.stat-card {
		background: var(--bg-card);
		border: 1px solid var(--border);
		border-radius: var(--radius-lg);
		padding: 20px;
	}

	.stat-label {
		font-size: 12px;
		color: var(--text-secondary);
		text-transform: uppercase;
		letter-spacing: 0.5px;
		margin-bottom: 8px;
	}

	.stat-value {
		font-size: 28px;
		font-weight: 700;
		letter-spacing: -1px;
	}

	.stat-value.error {
		color: var(--red);
	}

	.section-title {
		font-size: 15px;
		font-weight: 600;
		margin-bottom: 16px;
		color: var(--text-secondary);
	}

	.chart-section {
		margin-bottom: 32px;
	}

	.chart-container {
		background: var(--bg-card);
		border: 1px solid var(--border);
		border-radius: var(--radius-lg);
		padding: 20px;
		height: 280px;
	}

	.errors-section {
		margin-bottom: 32px;
	}

	.error-table {
		background: var(--bg-card);
		border: 1px solid var(--border);
		border-radius: var(--radius-lg);
		overflow: hidden;
	}

	.error-header {
		display: flex;
		justify-content: space-between;
		padding: 12px 20px;
		font-size: 11px;
		text-transform: uppercase;
		letter-spacing: 0.5px;
		color: var(--text-muted);
		border-bottom: 1px solid var(--border);
	}

	.error-row {
		display: flex;
		justify-content: space-between;
		padding: 14px 20px;
		border-bottom: 1px solid var(--border);
		transition: background 0.1s;
	}

	.error-row:last-child {
		border-bottom: none;
	}

	.error-row:hover {
		background: var(--bg-hover);
	}

	.service-name {
		font-weight: 500;
		font-family: 'JetBrains Mono', monospace;
		font-size: 13px;
	}

	.error-count {
		color: var(--red);
		font-weight: 600;
		font-family: 'JetBrains Mono', monospace;
		font-size: 13px;
	}

	.empty {
		color: var(--text-muted);
		padding: 40px;
		text-align: center;
	}

	@media (max-width: 768px) {
		.stats-grid {
			grid-template-columns: repeat(2, 1fr);
		}
	}
</style>
