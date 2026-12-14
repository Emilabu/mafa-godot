shader_type canvas_item;
// Trees sway gently in the wind: the top of each sprite shears, the base stays put.
void vertex() {
	float h = max(-VERTEX.y, 0.0);
	float ph = TIME * 0.67 + MODEL_MATRIX[3].y * 0.045;
	VERTEX.x += (sin(ph) * 0.03 + sin(ph * 2.3 + 1.7) * 0.012) * h;
}
