import { base } from '$app/paths'

export interface Entry {
	id: number
	type: string
	trace_id: string
	span_id: string
	parent_span_id: string
	service: string
	level: string
	status: string
	span_name: string
	message: string
	duration_ms: number
	metadata: unknown
	created_at: string
}

export interface SearchLogsParams {
	service?: string
	level?: string
	q?: string
	from?: string
	to?: string
	before_id?: number
	limit?: number
}

export interface DailySummary {
	total_logs: number
	total_traces: number
	total_errors: number
	total_entries: number
}

export interface TimelinePoint {
	hour: string
	count: number
}

export interface TopErrorService {
	service: string
	error_count: number
}

export interface StatsResponse {
	summary: DailySummary
	timeline: TimelinePoint[]
	top_errors: TopErrorService[]
}

function apiBase(): string {
	if (typeof window !== 'undefined' && window.location.port === '5173') {
		return ''
	}
	return ''
}

export async function searchLogs(params: SearchLogsParams = {}): Promise<{ logs: Entry[] }> {
	const url = new URL(`${apiBase()}/v1/logs`, window.location.origin)
	if (params.service) url.searchParams.set('service', params.service)
	if (params.level) url.searchParams.set('level', params.level)
	if (params.q) url.searchParams.set('q', params.q)
	if (params.from) url.searchParams.set('from', params.from)
	if (params.to) url.searchParams.set('to', params.to)
	if (params.before_id) url.searchParams.set('before_id', String(params.before_id))
	if (params.limit) url.searchParams.set('limit', String(params.limit))

	const res = await fetch(url.toString())
	return res.json()
}

export async function getTrace(traceId: string): Promise<{ entries: Entry[] }> {
	const res = await fetch(`${apiBase()}/v1/traces/${traceId}`)
	return res.json()
}

export async function getStats(): Promise<StatsResponse> {
	const res = await fetch(`${apiBase()}/v1/stats`)
	return res.json()
}

export async function getServices(): Promise<{ services: string[] }> {
	const res = await fetch(`${apiBase()}/v1/services`)
	return res.json()
}

export function connectStream(onMessage: (entries: Entry[]) => void): WebSocket {
	const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:'
	const ws = new WebSocket(`${protocol}//${window.location.host}/v1/logs/stream`)

	ws.onmessage = (event) => {
		try {
			const data = JSON.parse(event.data)
			const entries = Array.isArray(data) ? data : [data]
			onMessage(entries)
		} catch {
			// skip malformed messages
		}
	}

	return ws
}
