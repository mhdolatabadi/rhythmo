package store

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/mhdolatabadi/rhythmo/server/internal/transcription"
)

func TestTranscriptionQueue(t *testing.T) {
	pool := newTestPool(t)
	ctx := context.Background()
	users := NewUsers(pool)
	tracks := NewTracks(pool)
	jobs := NewTranscriptions(pool)
	alice, _ := users.Create(ctx, "alice@example.com", "hash")
	bob, _ := users.Create(ctx, "bob@example.com", "hash")
	makeTrack := func() Track {
		t.Helper()
		r, err := tracks.Create(ctx, alice.ID, NewTrack{Title: "مداحی", FileName: "a.mp3", ContentType: "audio/mpeg", SizeBytes: 5})
		if err != nil {
			t.Fatal(err)
		}
		return r
	}
	first, second, third := makeTrack(), makeTrack(), makeTrack()
	if err := jobs.Queue(ctx, bob.ID, first.ID, transcription.Request{Language: "ar"}); err != nil {
		t.Fatal(err)
	}
	if r, _ := jobs.Status(ctx, first.ID); r.State != "idle" {
		t.Fatal("another owner queued track")
	}
	for _, id := range []string{first.ID, second.ID, first.ID} {
		if err := jobs.Queue(ctx, alice.ID, id, transcription.Request{Language: "ar"}); err != nil {
			t.Fatal(err)
		}
	}
	health, err := jobs.QueueHealth(ctx)
	if err != nil || health.Queued != 2 || health.Processing != 0 || health.Failed != 0 {
		t.Fatalf("queued health = %+v err %v", health, err)
	}
	if err := jobs.Queue(ctx, alice.ID, third.ID, transcription.Request{Language: "ar"}); !errors.Is(err, transcription.ErrBusy) {
		t.Fatalf("limit: %v", err)
	}
	j, ok, err := jobs.Claim(ctx, time.Hour)
	if err != nil || !ok {
		t.Fatalf("claim: %v", err)
	}
	health, err = jobs.QueueHealth(ctx)
	if err != nil || health.Queued != 1 || health.Processing != 1 ||
		health.OldestPendingSeconds < 0 {
		t.Fatalf("processing health = %+v err %v", health, err)
	}
	if j.Language != "ar" {
		t.Fatalf("language lost on claim: %q", j.Language)
	}
	late := j
	late.Lease = late.Lease.Add(-time.Second)
	if err := jobs.Finish(ctx, late, transcription.Result{State: "done", Plain: "wrong"}); err != nil {
		t.Fatal(err)
	}
	if r, _ := jobs.Status(ctx, j.ID); r.State != "processing" {
		t.Fatal("stale lease saved")
	}
	if err := jobs.Finish(ctx, j, transcription.Result{State: "failed"}); err != nil {
		t.Fatal(err)
	}
	if err := jobs.Queue(ctx, alice.ID, j.ID, transcription.Request{Language: "ar"}); err != nil {
		t.Fatal(err)
	}
	j, ok, err = jobs.Claim(ctx, time.Hour)
	if err != nil || !ok {
		t.Fatal(err)
	}
	if err := tracks.Delete(ctx, alice.ID, j.ID); err != nil {
		t.Fatal(err)
	}
	if err := jobs.Finish(ctx, j, transcription.Result{State: "done", Plain: "یا حسین"}); err != nil {
		t.Fatal(err)
	}
	if r, _ := jobs.Status(ctx, j.ID); r.State != "idle" {
		t.Fatal("deleted track resurrected")
	}
}

func TestRegenerationPreservesLastSuccessfulText(t *testing.T) {
	pool := newTestPool(t)
	ctx := context.Background()
	user, err := NewUsers(pool).Create(ctx, "owner@example.com", "hash")
	if err != nil {
		t.Fatal(err)
	}
	track, err := NewTracks(pool).Create(ctx, user.ID, NewTrack{Title: "audio", FileName: "a.mp3", ContentType: "audio/mpeg", SizeBytes: 5})
	if err != nil {
		t.Fatal(err)
	}
	jobs := NewTranscriptions(pool)
	queue := func(language string, regenerate bool) {
		t.Helper()
		if err := jobs.Queue(ctx, user.ID, track.ID, transcription.Request{Language: language, Regenerate: regenerate}); err != nil {
			t.Fatal(err)
		}
	}
	claim := func(lease time.Duration, language string) transcription.Job {
		t.Helper()
		job, ok, err := jobs.Claim(ctx, lease)
		if err != nil || !ok || job.Language != language {
			t.Fatalf("claim: %+v, %v, %v", job, ok, err)
		}
		return job
	}
	finish := func(job transcription.Job, state, text string) {
		t.Helper()
		if err := jobs.Finish(ctx, job, transcription.Result{State: state, Plain: text, Synced: text}); err != nil {
			t.Fatal(err)
		}
	}
	check := func(state, text, language string) {
		t.Helper()
		result, err := jobs.Status(ctx, track.ID)
		if err != nil || result.State != state || result.Plain != text || result.Synced != text || result.Language != language {
			t.Fatalf("status: %+v, %v", result, err)
		}
	}
	queue("fa", false)
	finish(claim(time.Hour, "fa"), "done", "original")
	queue("ar", false)
	check("done", "original", "fa")
	queue("ar", true)
	queue("auto", true)
	check("queued", "original", "ar")
	first := claim(time.Hour, "ar")
	reclaimed := claim(0, "ar")
	finish(first, "done", "stale")
	check("processing", "original", "ar")
	finish(reclaimed, "failed", "")
	check("failed", "original", "ar")
	queue("auto", false)
	finish(claim(time.Hour, "auto"), "done", "replacement")
	check("done", "replacement", "auto")
}
